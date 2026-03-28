import Foundation
import Combine
import BPShared

/// Runtime model for a single registered Agent.
public class AgentInfo: ObservableObject, Identifiable {
    public let id: String
    /// The original project name used at registration (before auto-numbering).
    public let project: String
    /// Full path of the working directory, used to disambiguate same-named projects.
    public var path: String?
    @Published public var name: String?
    /// Short LLM model identifier, e.g. "claude4.6", "gpt4o", "kimi-k2.5".
    @Published public var model: String?
    @Published public var state: AgentState
    @Published public var message: String?
    @Published public var lastSeen: Date

    public init(id: String, project: String? = nil, path: String? = nil, name: String? = nil, model: String? = nil) {
        self.id = id
        self.project = project ?? id
        self.path = path
        self.name = name
        self.model = model
        self.state = .idle
        self.message = nil
        self.lastSeen = Date()
    }

    /// Display label: name if set, otherwise id.
    public var displayName: String { name ?? id }

    /// Short model label for UI display (e.g. "claude4.6").
    /// Falls back to name, then nil.
    public var modelLabel: String? { model ?? nil }
}

// MARK: - Snapshot Codable support

/// Lightweight Codable representation of AgentInfo for disk persistence.
public struct AgentSnapshot: Codable {
    public let id: String
    public let project: String
    public let path: String?
    public let name: String?
    public let model: String?
    public let state: String
    public let message: String?
    public let lastSeen: Date

    public init(from agent: AgentInfo) {
        self.id = agent.id
        self.project = agent.project
        self.path = agent.path
        self.name = agent.name
        self.model = agent.model
        self.state = agent.state.rawValue
        self.message = agent.message
        self.lastSeen = agent.lastSeen
    }

    /// Restore an AgentInfo from snapshot. State is forced to `.offline`
    /// since the agent hasn't reconnected yet after app restart.
    public func toAgentInfo() -> AgentInfo {
        let info = AgentInfo(id: id, project: project, path: path, name: name, model: model)
        info.state = .offline
        info.message = message
        info.lastSeen = lastSeen
        return info
    }
}
