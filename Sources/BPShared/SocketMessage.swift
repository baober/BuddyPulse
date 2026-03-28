import Foundation

/// Wire-format messages exchanged over the Unix Domain Socket.
/// JSON + newline delimited.
public enum SocketMessage: Codable, Sendable {
    // Legacy: kept for backward-compat decoding from older CLI versions
    case register(agent: String, name: String?, session: String?, model: String?, timestamp: Int64)
    case registerResponse(assignedAgent: String, sessionId: String)
    case unregister(agent: String, sessionId: String? = nil, timestamp: Int64)

    // Core messages (v2 — auto-registration via stateUpdate)
    case stateUpdate(agent: String, state: AgentState, message: String?, model: String? = nil, path: String? = nil, timestamp: Int64)
    case descriptionUpdate(agent: String, message: String, timestamp: Int64)
    case status(agent: String?, all: Bool)
    case statusResponse(agents: [[String: String]])
    case clear(agent: String)
    case stateResponse(warnings: [String])

    // MARK: - Coding Keys

    private enum CodingKeys: String, CodingKey {
        case command, agent, name, state, message, timestamp, all, agents, assignedAgent, session, model, warnings, sessionId, sessionExpired, path
    }

    // MARK: - Decodable

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let agent = try c.decodeIfPresent(String.self, forKey: .agent)

        if let command = try c.decodeIfPresent(String.self, forKey: .command) {
            switch command {
            case "register":
                let name = try c.decodeIfPresent(String.self, forKey: .name)
                let session = try c.decodeIfPresent(String.self, forKey: .session)
                let model = try c.decodeIfPresent(String.self, forKey: .model)
                let ts = try c.decode(Int64.self, forKey: .timestamp)
                self = .register(agent: agent ?? "", name: name, session: session, model: model, timestamp: ts)
            case "registerResponse":
                let assigned = try c.decode(String.self, forKey: .assignedAgent)
                let sessionId = try c.decodeIfPresent(String.self, forKey: .sessionId) ?? ""
                self = .registerResponse(assignedAgent: assigned, sessionId: sessionId)
            case "unregister":
                let sessionId = try c.decodeIfPresent(String.self, forKey: .sessionId)
                let ts = try c.decode(Int64.self, forKey: .timestamp)
                self = .unregister(agent: agent ?? "", sessionId: sessionId, timestamp: ts)
            case "descriptionUpdate":
                let message = try c.decode(String.self, forKey: .message)
                let ts = try c.decode(Int64.self, forKey: .timestamp)
                self = .descriptionUpdate(agent: agent ?? "", message: message, timestamp: ts)
            case "status":
                let all = try c.decodeIfPresent(Bool.self, forKey: .all) ?? false
                self = .status(agent: agent, all: all)
            case "statusResponse":
                let agents = try c.decode([[String: String]].self, forKey: .agents)
                self = .statusResponse(agents: agents)
            case "clear":
                self = .clear(agent: agent ?? "")
            case "stateResponse":
                let warnings = try c.decodeIfPresent([String].self, forKey: .warnings) ?? []
                self = .stateResponse(warnings: warnings)
            default:
                throw DecodingError.dataCorruptedError(forKey: .command, in: c,
                    debugDescription: "Unknown command: \(command)")
            }
        } else if let stateStr = try c.decodeIfPresent(String.self, forKey: .state) {
            guard let state = AgentState(rawValue: stateStr) else {
                throw DecodingError.dataCorruptedError(forKey: .state, in: c,
                    debugDescription: "Unknown state: \(stateStr)")
            }
            let message = try c.decodeIfPresent(String.self, forKey: .message)
            // name is decoded but ignored (backward compat with older CLI versions)
            let _ = try c.decodeIfPresent(String.self, forKey: .name)
            let model = try c.decodeIfPresent(String.self, forKey: .model)
            let path = try c.decodeIfPresent(String.self, forKey: .path)
            let ts = try c.decode(Int64.self, forKey: .timestamp)
            self = .stateUpdate(agent: agent ?? "", state: state, message: message, model: model, path: path, timestamp: ts)
        } else {
            throw DecodingError.dataCorruptedError(forKey: .command, in: c,
                debugDescription: "Message must have 'command' or 'state'")
        }
    }

    // MARK: - Encodable

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .register(let agent, let name, let session, let model, let ts):
            try c.encode("register", forKey: .command)
            try c.encode(agent, forKey: .agent)
            try c.encodeIfPresent(name, forKey: .name)
            try c.encodeIfPresent(session, forKey: .session)
            try c.encodeIfPresent(model, forKey: .model)
            try c.encode(ts, forKey: .timestamp)
        case .registerResponse(let assigned, let sessionId):
            try c.encode("registerResponse", forKey: .command)
            try c.encode(assigned, forKey: .assignedAgent)
            try c.encode(sessionId, forKey: .sessionId)
        case .unregister(let agent, let sessionId, let ts):
            try c.encode("unregister", forKey: .command)
            try c.encode(agent, forKey: .agent)
            try c.encodeIfPresent(sessionId, forKey: .sessionId)
            try c.encode(ts, forKey: .timestamp)
        case .stateUpdate(let agent, let state, let message, let model, let path, let ts):
            try c.encode(agent, forKey: .agent)
            try c.encode(state.rawValue, forKey: .state)
            try c.encodeIfPresent(message, forKey: .message)
            try c.encodeIfPresent(model, forKey: .model)
            try c.encodeIfPresent(path, forKey: .path)
            try c.encode(ts, forKey: .timestamp)
        case .descriptionUpdate(let agent, let message, let ts):
            try c.encode("descriptionUpdate", forKey: .command)
            try c.encode(agent, forKey: .agent)
            try c.encode(message, forKey: .message)
            try c.encode(ts, forKey: .timestamp)
        case .status(let agent, let all):
            try c.encode("status", forKey: .command)
            try c.encodeIfPresent(agent, forKey: .agent)
            try c.encode(all, forKey: .all)
        case .statusResponse(let agents):
            try c.encode("statusResponse", forKey: .command)
            try c.encode(agents, forKey: .agents)
        case .clear(let agent):
            try c.encode("clear", forKey: .command)
            try c.encode(agent, forKey: .agent)
        case .stateResponse(let warnings):
            try c.encode("stateResponse", forKey: .command)
            try c.encode(warnings, forKey: .warnings)
        }
    }

    // MARK: - Wire format

    /// Encode to JSON + newline for socket transmission.
    public func toJSONLine() throws -> String {
        let data = try JSONEncoder().encode(self)
        // JSONEncoder always produces valid UTF-8 data, so this force unwrap is safe.
        let jsonString = String(data: data, encoding: .utf8)!
        return jsonString + "\n"
    }

    /// Decode from a single JSON line (strips trailing newline).
    public static func fromJSONLine(_ line: String) throws -> SocketMessage {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [], debugDescription: "Invalid UTF-8 data"))
        }
        return try JSONDecoder().decode(SocketMessage.self, from: data)
    }
}
