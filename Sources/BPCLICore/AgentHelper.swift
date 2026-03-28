import Foundation
import BPShared

/// Shared helpers for CLI commands: agent ID resolution, state sending.
public enum AgentHelper {
    public static var isInteractive: Bool { isatty(STDOUT_FILENO) != 0 }

    /// Resolve the agent ID to use for a command.
    /// Priority: explicit --agent flag → BP_AGENT env → cwd directory name.
    public static func resolveAgent(_ explicit: String?) -> String {
        if let explicit { return explicit }
        if let env = ProcessInfo.processInfo.environment["BP_AGENT"] { return env }
        return URL(fileURLWithPath: FileManager.default.currentDirectoryPath).lastPathComponent
    }

    /// Resolve the working directory path.
    /// Priority: explicit --path flag → cwd.
    public static func resolvePath(_ explicit: String?) -> String {
        if let explicit { return explicit }
        return FileManager.default.currentDirectoryPath
    }

    /// Send a state update with model and path for auto-registration.
    public static func sendState(_ state: AgentState, message: String?, agent: String?, model: String?, path: String?, quiet: Bool) {
        let agentID = resolveAgent(agent)
        let resolvedPath = resolvePath(path)
        let msg = SocketMessage.stateUpdate(
            agent: agentID, state: state, message: message,
            model: model, path: resolvedPath,
            timestamp: Int64(Date().timeIntervalSince1970)
        )

        if let response = SocketClient.sendAndReceive(message: msg, to: BPConstants.socketPath) {
            if !quiet {
                print("[\(agentID)] \(state.rawValue): \(message ?? "")")
            }
            // Parse stateResponse for registration warnings
            do {
                let responseMsg = try SocketMessage.fromJSONLine(response)
                if case .stateResponse(let warnings) = responseMsg {
                    for warning in warnings {
                        print(warning)
                    }
                }
            } catch {
                // Ignore parse errors — backwards compatible with older server
            }
        } else if FileManager.default.fileExists(atPath: BPConstants.socketPath) {
            if !quiet {
                print("[\(agentID)] \(state.rawValue): \(message ?? "")")
            }
        } else if isInteractive {
            print("BuddyPulse is not running")
        }
    }

    /// Send a message update without changing state (shortcut: `bp say "msg"`).
    public static func sendMessage(_ message: String, agent: String?, quiet: Bool) {
        let agentID = resolveAgent(agent)
        let msg = SocketMessage.descriptionUpdate(agent: agentID, message: message,
                                                   timestamp: Int64(Date().timeIntervalSince1970))
        let ok = SocketClient.send(message: msg, to: BPConstants.socketPath)
        if !ok && isInteractive {
            print("BuddyPulse is not running")
        } else if ok && !quiet {
            print("[\(agentID)] \(message)")
        }
    }
}
