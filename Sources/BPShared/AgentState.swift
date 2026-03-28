import Foundation

/// The 9 possible states of an AI Agent in BuddyPulse.
public enum AgentState: String, Codable, CaseIterable, Sendable {
    case idle
    case writing
    case researching
    case executing
    case syncing
    case thinking
    case waiting
    case error
    case offline

    /// States that can be sent by the CLI (all except offline).
    public static let cliSendable: Set<AgentState> = {
        var all = Set(AgentState.allCases)
        all.remove(.offline)
        return all
    }()

    /// Localized display name (Chinese).
    public var displayName: String {
        switch self {
        case .idle:        return "待命"
        case .writing:     return "编码"
        case .researching: return "探索"
        case .executing:   return "执行"
        case .syncing:     return "同步"
        case .thinking:    return "思考"
        case .waiting:     return "等待"
        case .error:       return "异常"
        case .offline:     return "离线"
        }
    }
}
