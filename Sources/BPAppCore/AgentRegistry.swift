import Foundation
import Combine
import BPShared

/// In-memory store of registered Agents. Observable for UI binding.
public class AgentRegistry: ObservableObject {
    public static let maxAgents = 36

    @Published private var agents: [String: AgentInfo] = [:]
    private var insertionOrder: [String] = []

    public init() {}

    public var count: Int { agents.count }

    /// All agents sorted alphabetically by ID.
    public var allAgents: [AgentInfo] {
        insertionOrder.compactMap { agents[$0] }.sorted { $0.id < $1.id }
    }

    public func agent(id: String) -> AgentInfo? {
        agents[id]
    }

    // MARK: - Auto-Registration via State Update

    /// Upsert (register-or-update) an agent based on path + model.
    ///
    /// **De-duplication strategy** (ordered by priority):
    /// 1. Exact path+model match → update existing agent
    /// 2. Same project+model fallback: path may differ (cwd drift) but project
    ///    name and model match → reuse (prefer offline/idle agents first)
    /// 3. Model-empty merge: existing agent has same path but nil/empty model,
    ///    new report supplies a model → treat as same agent filling in info
    /// 4. No model provided — match by path only among model-less agents
    /// 5. Reclaim offline/idle agent with same project — prevents duplicate cards
    ///    when the same logical agent reconnects
    /// 6. Project ID is free → create new agent
    /// 7. Project ID taken → assign a new numbered ID
    ///
    /// Returns the assigned agent ID.
    @discardableResult
    public func upsertAgent(project: String, path: String?, model: String?) -> String {
        let effectivePath = path ?? project  // fallback to project name if no path

        // 1. Exact (path, model) match → update existing agent
        if let model, !model.isEmpty {
            if let existing = agents.values.first(where: {
                pathsEqual(agentPath($0), effectivePath) && $0.model == model
            }) {
                existing.path = path ?? existing.path
                existing.lastSeen = Date()
                return existing.id
            }
        }

        // 2. Same project + model fallback: path may differ due to cwd drift,
        //    but (project, model) match → reuse. Prefer offline/idle agents.
        if let model, !model.isEmpty {
            let candidates = agents.values.filter {
                $0.project == project && $0.model == model
            }
            // Prefer offline/idle to avoid hijacking an active agent
            let best = candidates.first(where: { $0.state == .offline || $0.state == .idle })
                        ?? candidates.first
            if let existing = best {
                existing.path = path ?? existing.path
                existing.lastSeen = Date()
                return existing.id
            }
        }

        // 3. Model-empty merge: existing agent with same path has no model,
        //    and the new report supplies one → fill in the missing info.
        if let model, !model.isEmpty {
            if let emptyModelAgent = agents.values.first(where: {
                pathsEqual(agentPath($0), effectivePath) &&
                ($0.model == nil || $0.model?.isEmpty == true)
            }) {
                emptyModelAgent.model = model
                emptyModelAgent.path = path ?? emptyModelAgent.path
                emptyModelAgent.lastSeen = Date()
                return emptyModelAgent.id
            }
        }

        // 4. No model provided — check if there's an agent with same path and also no model
        if model == nil || model?.isEmpty == true {
            if let existing = agents.values.first(where: {
                pathsEqual(agentPath($0), effectivePath) &&
                ($0.model == nil || $0.model?.isEmpty == true)
            }) {
                existing.path = path ?? existing.path
                existing.lastSeen = Date()
                return existing.id
            }
        }

        // 5. Reclaim offline/idle agent with same project — prevents duplicate
        //    cards when the same logical agent reconnects after timeout.
        //    Only reclaim when model is compatible (same, or one side is nil/empty).
        if let reclaimable = agents.values.first(where: {
            $0.project == project && ($0.state == .offline || $0.state == .idle) &&
            modelsCompatible($0.model, model)
        }) {
            reclaimable.model = model ?? reclaimable.model
            reclaimable.path = path ?? reclaimable.path
            reclaimable.lastSeen = Date()
            return reclaimable.id
        }

        // 6. Check if project ID is free
        if agents[project] == nil {
            guard agents.count < Self.maxAgents else { return project }
            let info = AgentInfo(id: project, project: project, path: path, model: model)
            agents[project] = info
            insertionOrder.append(project)
            objectWillChange.send()
            return project
        }

        // 7. Project ID taken — assign numbered ID
        guard agents.count < Self.maxAgents else { return project }
        let nextNum = nextNumber(forProject: project)
        let newID = project + String(format: "%02d", nextNum)
        let info = AgentInfo(id: newID, project: project, path: path, model: model)
        agents[newID] = info
        insertionOrder.append(newID)
        objectWillChange.send()
        return newID
    }

    /// Helper to get the effective path of an agent (path ?? project).
    private func agentPath(_ agent: AgentInfo) -> String {
        agent.path ?? agent.project
    }

    /// Normalize a path for comparison purposes:
    /// - Trim leading/trailing whitespace
    /// - Replace backslashes with forward slashes
    /// - Remove trailing slash(es)
    /// - Collapse consecutive slashes (e.g. `//` → `/`)
    /// - Case-insensitive (lowercased)
    ///
    /// Examples:
    ///   `/tmp/one/folder/`  → `/tmp/one/folder`
    ///   `\tmp\one\folder`   → `/tmp/one/folder`
    ///   `/Tmp/One/Folder`   → `/tmp/one/folder`
    ///   `/tmp//one///folder` → `/tmp/one/folder`
    static func normalizePath(_ raw: String) -> String {
        var p = raw.trimmingCharacters(in: .whitespaces)
        // Backslash → forward slash
        p = p.replacingOccurrences(of: "\\", with: "/")
        // Collapse consecutive slashes: replace repeated / with single /
        while p.contains("//") {
            p = p.replacingOccurrences(of: "//", with: "/")
        }
        // Remove trailing slash (but keep root "/")
        while p.count > 1 && p.hasSuffix("/") {
            p = String(p.dropLast())
        }
        // Case-insensitive
        p = p.lowercased()
        return p
    }

    /// Compare two paths after normalization.
    private func pathsEqual(_ a: String, _ b: String) -> Bool {
        Self.normalizePath(a) == Self.normalizePath(b)
    }

    /// Check if two model values are compatible for dedup purposes.
    /// Compatible means: same value, or at least one side is nil/empty.
    private func modelsCompatible(_ a: String?, _ b: String?) -> Bool {
        let aEmpty = a == nil || a?.isEmpty == true
        let bEmpty = b == nil || b?.isEmpty == true
        if aEmpty || bEmpty { return true }
        return a == b
    }

    // MARK: - Legacy register (kept for backward compat)

    /// Simple register by agent ID (used by old CLI or tests).
    @discardableResult
    public func register(agent id: String, name: String?, model: String? = nil) -> String {
        if agents[id] != nil {
            agents[id]?.name = name ?? agents[id]?.name
            agents[id]?.model = model ?? agents[id]?.model
            agents[id]?.state = .idle
            agents[id]?.lastSeen = Date()
            return id
        }
        guard agents.count < Self.maxAgents else { return id }
        let info = AgentInfo(id: id, project: id, name: name, model: model)
        agents[id] = info
        insertionOrder.append(id)
        objectWillChange.send()
        return id
    }

    public func unregister(agent id: String) {
        agents.removeValue(forKey: id)
        insertionOrder.removeAll { $0 == id }
        objectWillChange.send()
    }

    public func updateState(agent id: String, state: AgentState, message: String?, model: String? = nil, path: String? = nil) {
        guard let info = agents[id] else {
            // Auto-register unknown agent via upsert, then update state
            let project = id
            let assignedID = upsertAgent(project: project, path: path, model: model)
            if let info = agents[assignedID] {
                info.state = state
                info.message = message
                info.lastSeen = Date()
                objectWillChange.send()
            }
            return
        }
        info.state = state
        info.message = message
        if let model { info.model = model }
        if let path { info.path = path }
        info.lastSeen = Date()
        objectWillChange.send()
    }

    public func clear(agent id: String) {
        unregister(agent: id)
    }

    public func updateMessage(agent id: String, message: String) {
        guard let info = agents[id] else { return }
        info.message = message
        info.lastSeen = Date()
        objectWillChange.send()
    }

    /// Check if an agent's registration info is incomplete.
    /// Returns an array of warning messages for missing fields.
    public func registrationWarnings(agent id: String) -> [String] {
        guard let info = agents[id] else { return [] }
        var warnings: [String] = []
        if info.model == nil || info.model?.isEmpty == true {
            warnings.append("⚠️ model missing: add --model <name> to your bp command")
        }
        return warnings
    }

    // MARK: - Room Label

    /// The label to show on the room for a given agent.
    public func roomLabel(for agentInfo: AgentInfo) -> String {
        agentInfo.id
    }

    // MARK: - Offline detection

    public func setLastSeen(agent id: String, date: Date) {
        agents[id]?.lastSeen = date
    }

    public func checkOfflineAgents(timeout: TimeInterval) {
        let cutoff = Date().addingTimeInterval(-timeout)
        for info in agents.values {
            if info.state != .offline && info.lastSeen < cutoff {
                info.state = .offline
            }
        }
        objectWillChange.send()
    }

    /// Remove agents that have been offline for longer than `gracePeriod` seconds.
    public func purgeStaleAgents(offlineGracePeriod gracePeriod: TimeInterval) {
        let cutoff = Date().addingTimeInterval(-gracePeriod)
        var removed = false
        for info in agents.values {
            if info.state == .offline && info.lastSeen < cutoff {
                agents.removeValue(forKey: info.id)
                insertionOrder.removeAll { $0 == info.id }
                removed = true
            }
        }
        if removed {
            objectWillChange.send()
        }
    }

    // MARK: - Status Export

    /// Export agent status data for statusResponse.
    public func statusData(agentID: String? = nil, all: Bool = false) -> [[String: String]] {
        let formatter = ISO8601DateFormatter()
        let agentsToExport: [AgentInfo]

        if all {
            agentsToExport = allAgents
        } else if let id = agentID {
            agentsToExport = agents[id].map { [$0] } ?? []
        } else {
            agentsToExport = []
        }

        return agentsToExport.map { info in
            var dict: [String: String] = [
                "agent": info.id,
                "state": info.state.rawValue,
                "lastSeen": formatter.string(from: info.lastSeen)
            ]
            if let model = info.model {
                dict["model"] = model
            }
            if let message = info.message {
                dict["message"] = message
            }
            if let path = info.path {
                dict["path"] = path
            }
            dict["project"] = info.project
            return dict
        }
    }

    // MARK: - Snapshot Persistence

    /// Save current agent list to disk as a JSON snapshot.
    public func saveSnapshot(to path: String? = nil) {
        let filePath = path ?? BPConstants.snapshotPath
        let snapshots = agents.values.map { AgentSnapshot(from: $0) }
        guard !snapshots.isEmpty else {
            try? FileManager.default.removeItem(atPath: filePath)
            return
        }
        do {
            let dir = (filePath as NSString).deletingLastPathComponent
            try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshots)
            try data.write(to: URL(fileURLWithPath: filePath))
        } catch {
            NSLog("BuddyPulse: Failed to save agent snapshot: \(error)")
        }
    }

    /// Restore agents from a previously saved snapshot.
    @discardableResult
    public func restoreSnapshot(from path: String? = nil) -> Int {
        let filePath = path ?? BPConstants.snapshotPath
        guard FileManager.default.fileExists(atPath: filePath),
              let data = try? Data(contentsOf: URL(fileURLWithPath: filePath)) else {
            return 0
        }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let snapshots = try decoder.decode([AgentSnapshot].self, from: data)
            var restored = 0
            for snapshot in snapshots {
                guard agents[snapshot.id] == nil else { continue }
                guard agents.count < Self.maxAgents else { break }
                let info = snapshot.toAgentInfo()
                agents[info.id] = info
                insertionOrder.append(info.id)
                restored += 1
            }
            if restored > 0 {
                objectWillChange.send()
            }
            return restored
        } catch {
            NSLog("BuddyPulse: Failed to restore agent snapshot: \(error)")
            return 0
        }
    }

    /// Delete the snapshot file.
    public func clearSnapshot(at path: String? = nil) {
        let filePath = path ?? BPConstants.snapshotPath
        try? FileManager.default.removeItem(atPath: filePath)
    }

    // MARK: - Private

    private func nextNumber(forProject project: String) -> Int {
        var maxNum = 1
        for key in agents.keys where agents[key]?.project == project {
            if key.hasPrefix(project), key.count > project.count {
                let suffix = String(key.dropFirst(project.count))
                if let num = Int(suffix) {
                    maxNum = max(maxNum, num)
                }
            }
        }
        return maxNum + 1
    }
}
