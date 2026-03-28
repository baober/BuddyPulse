import Foundation
import BPShared
import BPAppCore

/// Listens on a Unix Domain Socket for incoming bp CLI messages.
public class SocketServer {
    private let path: String
    private let registry: AgentRegistry
    private let historyStore: HistoryStore?
    private var serverFD: Int32 = -1
    private var isRunning = false
    private let acceptQueue = DispatchQueue(label: "com.buddypulse.socketserver.accept", qos: .utility)
    private let clientQueue = DispatchQueue(label: "com.buddypulse.socketserver.client", qos: .utility, attributes: .concurrent)

    public init(path: String = BPConstants.socketPath, registry: AgentRegistry, historyStore: HistoryStore? = nil) {
        self.path = path
        self.registry = registry
        self.historyStore = historyStore
    }

    public func start() throws {
        try? FileManager.default.removeItem(atPath: path)

        serverFD = socket(AF_UNIX, SOCK_STREAM, 0)
        guard serverFD >= 0 else {
            throw ServerError.socketCreationFailed
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path.0) { ptr in
            path.withCString { cstr in _ = strcpy(ptr, cstr) }
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(serverFD, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindResult == 0 else {
            close(serverFD)
            throw ServerError.bindFailed(errno: errno)
        }

        guard listen(serverFD, 5) == 0 else {
            close(serverFD)
            throw ServerError.listenFailed
        }

        isRunning = true
        acceptQueue.async { [weak self] in self?.acceptLoop() }
    }

    public func stop() {
        isRunning = false
        if serverFD >= 0 {
            close(serverFD)
            serverFD = -1
        }
        try? FileManager.default.removeItem(atPath: path)
    }

    // MARK: - Private

    private func acceptLoop() {
        while isRunning {
            let clientFD = accept(serverFD, nil, nil)
            guard clientFD >= 0 else { continue }
            clientQueue.async { [weak self] in
                self?.handleClient(fd: clientFD)
            }
        }
    }

    private func handleClient(fd: Int32) {
        defer { close(fd) }
        var buffer = [UInt8](repeating: 0, count: 8192)
        let bytesRead = read(fd, &buffer, buffer.count)
        guard bytesRead > 0 else { return }

        let data = String(bytes: buffer[0..<bytesRead], encoding: .utf8) ?? ""
        let lines = data.split(separator: "\n", omittingEmptySubsequences: true)

        for line in lines {
            do {
                let message = try SocketMessage.fromJSONLine(String(line))
                switch message {
                case .status(let agentID, let all):
                    handleStatusRequest(fd: fd, agentID: agentID, all: all)
                case .stateUpdate(let agent, let state, let msg, let model, let path, _):
                    handleStateUpdate(fd: fd, agent: agent, state: state, message: msg, model: model, path: path)
                case .register(let agent, _, _, let model, _):
                    // Legacy: translate register into an idle state update
                    handleStateUpdate(fd: fd, agent: agent, state: .idle, message: nil, model: model, path: nil)
                default:
                    DispatchQueue.main.async { [weak self] in
                        self?.dispatch(message)
                    }
                }
            } catch {
                // Ignore malformed messages
            }
        }
    }

    private func handleStateUpdate(fd: Int32, agent: String, state: AgentState, message: String?, model: String?, path: String?) {
        var warnings: [String] = []
        var assignedID = agent

        DispatchQueue.main.sync { [weak self] in
            guard let self else { return }
            // Auto-register via upsert (path + model as key)
            let project = agent
            assignedID = self.registry.upsertAgent(project: project, path: path, model: model)
            // Update the state
            self.registry.updateState(agent: assignedID, state: state, message: message, model: model, path: path)
            self.historyStore?.record(agent: assignedID, state: state.rawValue, message: message)
            warnings = self.registry.registrationWarnings(agent: assignedID)
        }

        // Send back warnings (if any)
        let response = SocketMessage.stateResponse(warnings: warnings)
        do {
            let line = try response.toJSONLine()
            let data = Array(line.utf8)
            _ = write(fd, data, data.count)
        } catch {
            // Ignore write errors
        }
    }

    private func handleStatusRequest(fd: Int32, agentID: String?, all: Bool) {
        var statusAgents: [[String: String]] = []
        DispatchQueue.main.sync { [weak self] in
            statusAgents = self?.registry.statusData(agentID: agentID, all: all) ?? []
        }

        let response = SocketMessage.statusResponse(agents: statusAgents)
        do {
            let line = try response.toJSONLine()
            let data = Array(line.utf8)
            _ = write(fd, data, data.count)
        } catch {
            // Ignore write errors
        }
    }

    private func dispatch(_ message: SocketMessage) {
        switch message {
        case .register:
            // Handled by handleStateUpdate (legacy compat), should not reach here
            break
        case .registerResponse:
            break
        case .unregister(let agent, _, _):
            // Legacy: still honor unregister from old CLI
            registry.unregister(agent: agent)
            historyStore?.record(agent: agent, state: "unregister", message: nil)
        case .stateUpdate:
            // Handled by handleStateUpdate, should not reach here
            break
        case .descriptionUpdate(let agent, let msg, _):
            registry.updateMessage(agent: agent, message: msg)
        case .clear(let agent):
            registry.clear(agent: agent)
        case .status, .statusResponse, .stateResponse:
            break
        }
    }

    enum ServerError: Error {
        case socketCreationFailed
        case bindFailed(errno: Int32)
        case listenFailed
    }
}
