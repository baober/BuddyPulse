import XCTest
@testable import BPShared

final class AgentStateTests: XCTestCase {

    func testAllCasesExist() {
        let all: [AgentState] = [.idle, .writing, .researching, .executing, .syncing, .thinking, .waiting, .error, .offline]
        XCTAssertEqual(all.count, 9)
    }

    func testRawValues() {
        XCTAssertEqual(AgentState.idle.rawValue, "idle")
        XCTAssertEqual(AgentState.writing.rawValue, "writing")
        XCTAssertEqual(AgentState.researching.rawValue, "researching")
        XCTAssertEqual(AgentState.executing.rawValue, "executing")
        XCTAssertEqual(AgentState.syncing.rawValue, "syncing")
        XCTAssertEqual(AgentState.thinking.rawValue, "thinking")
        XCTAssertEqual(AgentState.waiting.rawValue, "waiting")
        XCTAssertEqual(AgentState.error.rawValue, "error")
        XCTAssertEqual(AgentState.offline.rawValue, "offline")
    }

    func testCodableRoundTrip() throws {
        let state = AgentState.writing
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(AgentState.self, from: data)
        XCTAssertEqual(state, decoded)
    }

    func testCLISendableStates() {
        // offline should NOT be in CLI-sendable set
        let sendable = AgentState.cliSendable
        XCTAssertTrue(sendable.contains(.idle))
        XCTAssertTrue(sendable.contains(.error))
        XCTAssertFalse(sendable.contains(.offline))
        XCTAssertEqual(sendable.count, 8)
    }
}
