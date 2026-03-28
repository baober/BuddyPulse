import Foundation
import SQLite3

/// A recorded Agent state event from the SQLite history database.
public struct HistoryEvent {
    public let id: Int64
    public let agent: String
    public let state: String
    public let message: String?
    public let timestamp: Int64

    public init(id: Int64, agent: String, state: String, message: String?, timestamp: Int64) {
        self.id = id
        self.agent = agent
        self.state = state
        self.message = message
        self.timestamp = timestamp
    }
}

/// SQLite-backed store for Agent state history.
/// Thread safety: all operations are serialized via internal queue.
public class HistoryStore {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.buddypulse.historystore")

    /// Open or create a SQLite database at the given path.
    /// Creates the `events` table and indexes if they don't exist.
    public init(path: String) {
        // Ensure parent directory exists
        let dir = (path as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        guard sqlite3_open(path, &db) == SQLITE_OK else {
            NSLog("BuddyPulse: Failed to open database at \(path)")
            return
        }

        // Enable WAL mode for better concurrent read performance
        exec("PRAGMA journal_mode=WAL")

        // Create table and indexes
        exec("""
            CREATE TABLE IF NOT EXISTS events (
                id        INTEGER PRIMARY KEY AUTOINCREMENT,
                agent     TEXT NOT NULL,
                state     TEXT NOT NULL,
                message   TEXT,
                timestamp INTEGER NOT NULL
            )
        """)
        exec("CREATE INDEX IF NOT EXISTS idx_events_agent ON events(agent)")
        exec("CREATE INDEX IF NOT EXISTS idx_events_timestamp ON events(timestamp)")
    }

    deinit {
        close()
    }

    /// Close the database connection.
    public func close() {
        queue.sync {
            if let db = db {
                sqlite3_close(db)
                self.db = nil
            }
        }
    }

    /// Record a state event.
    public func record(agent: String, state: String, message: String?) {
        let ts = Int64(Date().timeIntervalSince1970)
        queue.async { [weak self] in
            guard let self, let db = self.db else { return }
            var stmt: OpaquePointer?
            let sql = "INSERT INTO events (agent, state, message, timestamp) VALUES (?, ?, ?, ?)"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }

            sqlite3_bind_text(stmt, 1, (agent as NSString).utf8String, -1, nil)
            sqlite3_bind_text(stmt, 2, (state as NSString).utf8String, -1, nil)
            if let message {
                sqlite3_bind_text(stmt, 3, (message as NSString).utf8String, -1, nil)
            } else {
                sqlite3_bind_null(stmt, 3)
            }
            sqlite3_bind_int64(stmt, 4, ts)
            sqlite3_step(stmt)
        }
    }

    /// Record a state event with explicit timestamp (for testing).
    public func record(agent: String, state: String, message: String?, timestamp: Int64) {
        queue.sync { [weak self] in
            guard let self, let db = self.db else { return }
            var stmt: OpaquePointer?
            let sql = "INSERT INTO events (agent, state, message, timestamp) VALUES (?, ?, ?, ?)"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }

            sqlite3_bind_text(stmt, 1, (agent as NSString).utf8String, -1, nil)
            sqlite3_bind_text(stmt, 2, (state as NSString).utf8String, -1, nil)
            if let message {
                sqlite3_bind_text(stmt, 3, (message as NSString).utf8String, -1, nil)
            } else {
                sqlite3_bind_null(stmt, 3)
            }
            sqlite3_bind_int64(stmt, 4, timestamp)
            sqlite3_step(stmt)
        }
    }

    /// Query events with optional filters.
    /// - Parameters:
    ///   - agent: Filter by agent ID (nil = all agents)
    ///   - since: Only events after this date (nil = no lower bound)
    ///   - until: Only events before this date (nil = no upper bound)
    public func query(agent: String? = nil, since: Date? = nil, until: Date? = nil) -> [HistoryEvent] {
        queue.sync { [weak self] () -> [HistoryEvent] in
            guard let self, let db = self.db else { return [] }

            var conditions: [String] = []
            var bindings: [(Int32, Any)] = []
            var paramIndex: Int32 = 1

            if let agent {
                conditions.append("agent = ?")
                bindings.append((paramIndex, agent))
                paramIndex += 1
            }
            if let since {
                conditions.append("timestamp >= ?")
                bindings.append((paramIndex, Int64(since.timeIntervalSince1970)))
                paramIndex += 1
            }
            if let until {
                conditions.append("timestamp <= ?")
                bindings.append((paramIndex, Int64(until.timeIntervalSince1970)))
                paramIndex += 1
            }

            var sql = "SELECT id, agent, state, message, timestamp FROM events"
            if !conditions.isEmpty {
                sql += " WHERE " + conditions.joined(separator: " AND ")
            }
            sql += " ORDER BY timestamp ASC"

            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }

            for (idx, value) in bindings {
                if let str = value as? String {
                    sqlite3_bind_text(stmt, idx, (str as NSString).utf8String, -1, nil)
                } else if let int = value as? Int64 {
                    sqlite3_bind_int64(stmt, idx, int)
                }
            }

            var results: [HistoryEvent] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                let id = sqlite3_column_int64(stmt, 0)
                let agent = String(cString: sqlite3_column_text(stmt, 1))
                let state = String(cString: sqlite3_column_text(stmt, 2))
                let message: String? = sqlite3_column_type(stmt, 3) != SQLITE_NULL
                    ? String(cString: sqlite3_column_text(stmt, 3))
                    : nil
                let ts = sqlite3_column_int64(stmt, 4)
                results.append(HistoryEvent(id: id, agent: agent, state: state, message: message, timestamp: ts))
            }
            return results
        }
    }

    /// Delete events older than retentionDays days.
    public func cleanup(retentionDays: Int) {
        let cutoff = Int64(Date().timeIntervalSince1970) - Int64(retentionDays) * 86400
        queue.sync { [weak self] in
            guard let self, let db = self.db else { return }
            var stmt: OpaquePointer?
            let sql = "DELETE FROM events WHERE timestamp < ?"
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, cutoff)
            sqlite3_step(stmt)
        }
    }

    // MARK: - Private

    private func exec(_ sql: String) {
        sqlite3_exec(db, sql, nil, nil, nil)
    }
}
