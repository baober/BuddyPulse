import XCTest
@testable import BPAppCore

final class HistoryStoreTests: XCTestCase {
    private var dbPath: String!

    override func setUp() {
        super.setUp()
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BPHistoryTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        dbPath = tempDir.appendingPathComponent("test.db").path
    }

    override func tearDown() {
        let dir = (dbPath as NSString).deletingLastPathComponent
        try? FileManager.default.removeItem(atPath: dir)
        super.tearDown()
    }

    func testCreateAndInsert() {
        let store = HistoryStore(path: dbPath)
        store.record(agent: "test-agent", state: "writing", message: "editing file", timestamp: 1000)
        let events = store.query()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].agent, "test-agent")
        XCTAssertEqual(events[0].state, "writing")
        XCTAssertEqual(events[0].message, "editing file")
        XCTAssertEqual(events[0].timestamp, 1000)
        store.close()
    }

    func testQueryByAgent() {
        let store = HistoryStore(path: dbPath)
        store.record(agent: "agent-A", state: "writing", message: nil, timestamp: 1000)
        store.record(agent: "agent-B", state: "researching", message: "reading code", timestamp: 1001)
        store.record(agent: "agent-A", state: "executing", message: "testing", timestamp: 1002)

        let agentA = store.query(agent: "agent-A")
        XCTAssertEqual(agentA.count, 2)
        XCTAssertTrue(agentA.allSatisfy { $0.agent == "agent-A" })

        let agentB = store.query(agent: "agent-B")
        XCTAssertEqual(agentB.count, 1)
        XCTAssertEqual(agentB[0].state, "researching")
        store.close()
    }

    func testQueryByTimeRange() {
        let store = HistoryStore(path: dbPath)
        store.record(agent: "a", state: "idle", message: nil, timestamp: 100)
        store.record(agent: "a", state: "writing", message: nil, timestamp: 200)
        store.record(agent: "a", state: "executing", message: nil, timestamp: 300)

        let since200 = store.query(since: Date(timeIntervalSince1970: 200))
        XCTAssertEqual(since200.count, 2)

        let until200 = store.query(until: Date(timeIntervalSince1970: 200))
        XCTAssertEqual(until200.count, 2) // 100 and 200

        let range = store.query(
            since: Date(timeIntervalSince1970: 150),
            until: Date(timeIntervalSince1970: 250)
        )
        XCTAssertEqual(range.count, 1)
        XCTAssertEqual(range[0].timestamp, 200)
        store.close()
    }

    func testCleanup() {
        let store = HistoryStore(path: dbPath)
        let now = Int64(Date().timeIntervalSince1970)
        let twoDaysAgo = now - 2 * 86400
        store.record(agent: "old", state: "idle", message: nil, timestamp: twoDaysAgo)
        store.record(agent: "recent", state: "writing", message: nil, timestamp: now)

        store.cleanup(retentionDays: 1)
        let events = store.query()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].agent, "recent")
        store.close()
    }

    func testEmptyQuery() {
        let store = HistoryStore(path: dbPath)
        let events = store.query()
        XCTAssertTrue(events.isEmpty)
        store.close()
    }
}
