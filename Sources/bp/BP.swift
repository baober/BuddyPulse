import Foundation
import ArgumentParser
import BPShared
import BPCLICore

@main
struct BP: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bp",
        abstract: "BuddyPulse CLI — report AI Agent status",
        version: "BuddyPulse CLI v\(BPConstants.version)",
        subcommands: [
            Writing.self,
            Researching.self,
            Executing.self,
            Syncing.self,
            Thinking.self,
            Waiting.self,
            Error_.self,
            Finish.self,
            Status.self,
            Clear.self,
            Say.self,
            // Legacy subcommands (kept for backward compat with older rules)
            Register.self,
            Unregister.self,
            Idle.self,
        ],
        defaultSubcommand: nil
    )
}

// MARK: - State Subcommands (all share --model, --path)

struct Writing: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'writing' state")
    @Argument(help: "Description") var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.writing, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Researching: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'researching' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.researching, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Executing: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'executing' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.executing, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Syncing: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'syncing' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.syncing, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Thinking: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'thinking' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.thinking, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Waiting: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report 'waiting' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.waiting, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Error_: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "error", abstract: "Report 'error' state")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.error, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

struct Finish: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report task completion (agent goes idle)")
    @Argument var message: String?
    @Option(name: .long, help: "LLM model (e.g. claude4.6, gpt4o)") var model: String?
    @Option(name: .long, help: "Working directory full path") var path: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.idle, message: message, agent: agent, model: model, path: path, quiet: quiet) }
}

/// Quick message shortcut: `bp say "msg"` (or use subcommands directly).
struct Say: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Send a quick message update"
    )
    @Argument(help: "Message text") var message: String
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false

    func run() {
        AgentHelper.sendMessage(message, agent: agent, quiet: quiet)
    }
}

struct Status: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Query agent status")
    @Flag(name: .long, help: "Show all agents") var all = false
    @Option(name: .long) var agent: String?
    func run() {
        let agentID = AgentHelper.resolveAgent(agent)
        let msg = SocketMessage.status(agent: all ? nil : agentID, all: all)

        guard let response = SocketClient.sendAndReceive(message: msg, to: BPConstants.socketPath) else {
            if AgentHelper.isInteractive { print("BuddyPulse is not running") }
            return
        }

        do {
            let responseMessage = try SocketMessage.fromJSONLine(response)
            if case .statusResponse(let agents) = responseMessage {
                if agents.isEmpty {
                    if AgentHelper.isInteractive { print("No agents found") }
                } else {
                    for agentInfo in agents {
                        let name = agentInfo["agent"] ?? "unknown"
                        let state = agentInfo["state"] ?? "unknown"
                        let message = agentInfo["message"]
                        let model = agentInfo["model"]
                        var line = name
                        if let m = model, !m.isEmpty { line += " (\(m))" }
                        line += ": \(state)"
                        if let msg = message, !msg.isEmpty { line += " - \(msg)" }
                        print(line)
                    }
                }
            }
        } catch {
            if AgentHelper.isInteractive { print("Failed to parse response") }
        }
    }
}

struct Clear: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Clear an agent")
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() {
        let agentID = AgentHelper.resolveAgent(agent)
        let msg = SocketMessage.clear(agent: agentID)
        let ok = SocketClient.send(message: msg, to: BPConstants.socketPath)
        if ok && !quiet { print("Cleared agent: \(agentID)") }
    }
}

// MARK: - Legacy Commands (backward compat with older rules)

struct Register: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "(Legacy) Register an agent — now handled automatically via state updates",
        shouldDisplay: false
    )
    @Option(name: .long) var agent: String?
    @Option(name: .long) var name: String?  // Accepted but ignored (backward compat)
    @Option(name: .long) var model: String?
    @Flag(name: .long) var quiet = false

    func run() {
        // Translate legacy register into a state update (idle with model)
        AgentHelper.sendState(.idle, message: nil, agent: agent, model: model, path: nil, quiet: quiet)
    }
}

struct Unregister: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "(Legacy) Unregister an agent — agents are now auto-cleaned on timeout",
        shouldDisplay: false
    )
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false

    func run() {
        if !quiet { print("Unregister is deprecated; agents are auto-cleaned on timeout.") }
    }
}

struct Idle: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "(Legacy) Report 'idle' state — use 'finish' instead",
        shouldDisplay: false
    )
    @Argument var message: String?
    @Option(name: .long) var agent: String?
    @Flag(name: .long) var quiet = false
    func run() { AgentHelper.sendState(.idle, message: message, agent: agent, model: nil, path: nil, quiet: quiet) }
}
