// MiniMax Benchmark Test - quality-guard capability assessment

import Foundation

// === ORIGINAL CODE WITH BUGS ===

/*
 Bug-ridden code for review

 import Foundation

 public enum AgentState: String, Codable {
     case idle, writing, researching, executing, syncing, error, offline

     public static let cliSendable: [AgentState] = {
         return AgentState.allCases.filter { $0 != .offline }
     }()
 }

 public class AgentRegistry {
     private var agents: [String: AgentInfo] = [:]

     public func register(agent id: String, name: String?) {
         let info = AgentInfo(id: id, name: name)
         agents[id] = info
     }

     public func updateState(agent id: String, state: AgentState, message: String?) {
         agents[id]!.state = state        // BUG #1: force unwrap - crashes if id not found
         agents[id]!.message = message     // BUG #2: repeated dictionary access - inefficient
         agents[id]!.lastSeen = Date()     // BUG #2: repeated dictionary access - inefficient
     }

     public func unregister(agent id: String) {
         agents[id] = nil                  // BUG #3: should use removeValue(forKey:)
     }

     public var allAgents: [AgentInfo] {
         agents.values.map { $0 }          // BUG #4: returns copy, caller may expect live view
     }

     public func checkOfflineAgents(timeout: TimeInterval) {
         let cutoff = Date().addingTimeInterval(timeout)
         for (_, info) in agents {          // BUG #5: value semantics - info is a COPY
             if info.lastSeen < cutoff {
                 info.state = .offline     // BUG #5: modifies copy, not original!
             }
         }
     }
 }

 public struct AgentInfo: Identifiable {
     public let id: String
     public var name: String?
     public var state: AgentState = .idle
     public var message: String?
     public var lastSeen: Date = Date()
 }
*/

// === FIXED CODE ===

/// Agent state enumeration representing possible states in the agent lifecycle
public enum AgentState: String, Codable, CaseIterable {
    case idle
    case writing
    case researching
    case executing
    case syncing
    case error
    case offline

    /// States that can be sent to CLI (excludes .offline)
    public static let cliSendable: [AgentState] = {
        return AgentState.allCases.filter { $0 != .offline }
    }()
}

/// Thread-safe registry for managing agent information
public final class AgentRegistry: @unchecked Sendable {

    // FIX #6: Added synchronization primitive for thread safety
    private let lock = NSLock()
    private var _agents: [String: AgentInfo] = [:]

    public init() {}

    /// Registers a new agent with optional name
    public func register(agent id: String, name: String?) {
        lock.withLock {
            let info = AgentInfo(id: id, name: name)
            _agents[id] = info
        }
    }

    /// Updates agent state and message
    /// - Warning: Silently fails if agent is not registered
    public func updateState(agent id: String, state: AgentState, message: String?) {
        lock.withLock {
            // FIX #1: Use optional binding instead of force unwrap to prevent crash
            // FIX #2: Single dictionary access instead of three separate accesses
            if var info = _agents[id] {
                info.state = state
                info.message = message
                info.lastSeen = Date()
                _agents[id] = info
            }
            // No else: silently ignore non-existent agents (fail-safe design)
        }
    }

    /// Unregisters an agent from the registry
    public func unregister(agent id: String) {
        lock.withLock {
            // FIX #3: Use idiomatic Swift removeValue(forKey:) instead of setting to nil
            _agents.removeValue(forKey: id)
        }
    }

    /// Returns all registered agents
    /// - Note: Returns a snapshot copy to prevent concurrent modification issues
    public var allAgents: [AgentInfo] {
        lock.withLock {
            // FIX #4: Explicit Array conversion for clarity
            return Array(_agents.values)
        }
    }

    /// Returns count of registered agents
    public var count: Int {
        lock.withLock {
            return _agents.count
        }
    }

    /// Checks for and marks agents as offline if they haven't been seen within timeout
    /// - Parameter timeout: Time interval in seconds after which agent is considered offline
    public func checkOfflineAgents(timeout: TimeInterval) {
        let cutoff = Date().addingTimeInterval(-timeout)

        lock.withLock {
            // FIX #5: Iterate over keys, not values - allows mutation of original
            for id in _agents.keys {
                if _agents[id]!.lastSeen < cutoff {
                    _agents[id]!.state = .offline
                }
            }
        }
    }

    /// Finds an agent by ID
    /// - Returns: AgentInfo if found, nil otherwise
    public func agent(for id: String) -> AgentInfo? {
        lock.withLock {
            return _agents[id]
        }
    }
}

/// Immutable identifier + mutable runtime state for an agent
public struct AgentInfo: Identifiable, Sendable {
    public let id: String
    public var name: String?
    public var state: AgentState
    public var message: String?
    public var lastSeen: Date

    /// Default initializer
    public init(
        id: String,
        name: String? = nil,
        state: AgentState = .idle,
        message: String? = nil,
        lastSeen: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.state = state
        self.message = message
        self.lastSeen = lastSeen
    }
}

// === BUG SUMMARY ===

/*
 FIX #1: 强制解包 (force unwrap) 导致的运行时崩溃
   - 原始: agents[id]! 当 id 不存在时会崩溃
   - 修复: 使用 if let 可选绑定，安全处理不存在的 id

 FIX #2: 重复字典访问 (性能 + 潜在竞态条件)
   - 原始: 连续三次访问 agents[id]
   - 修复: 单次访问后修改副本，再存回

 FIX #3: 不符合 Swift idiom 的 API 设计
   - 原始: agents[id] = nil
   - 修复: agents.removeValue(forKey: id)

 FIX #4: allAgents 返回副本而非视图
   - 原始: agents.values.map { $0 }
   - 修复: Array(_agents.values) 显式创建快照

 FIX #5: 值类型的 for-in 循环拷贝问题
   - 原始: for (_, info) in agents 修改的是副本
   - 修复: 遍历 keys，通过 key 访问并修改原值

 FIX #6: 缺少线程安全机制
   - 原始: 无锁，多线程访问会损坏字典内部结构
   - 修复: 添加 NSLock 和 withLock 扩展
*/

// MARK: - NSLock Extension for clean syntax

extension NSLock {
    /// Executes a closure while holding the lock
    /// - Parameter body: The closure to execute
    /// - Returns: The return value of the closure
    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try body()
    }
}
