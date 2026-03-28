import XCTest
@testable import BPShared

final class SocketMessageTests: XCTestCase {

    func testStateUpdateEncode() throws {
        let msg = SocketMessage.stateUpdate(
            agent: "proj-A", state: .writing, message: "editing auth.swift",
            model: "claude4.6", path: "/tmp/proj-A",
            timestamp: 1711000001
        )
        let data = try JSONEncoder().encode(msg)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(json["state"] as? String, "writing")
        XCTAssertEqual(json["message"] as? String, "editing auth.swift")
        XCTAssertNil(json["name"], "stateUpdate should no longer encode name")
        XCTAssertEqual(json["model"] as? String, "claude4.6")
        XCTAssertEqual(json["path"] as? String, "/tmp/proj-A")
        XCTAssertNil(json["command"])
    }

    func testDecodeStateUpdate() throws {
        // JSON may still contain "name" from older CLI versions — should decode without error
        let json = #"{"state":"researching","message":"reading files","agent":"proj-B","name":"探索代码","model":"gpt4o","path":"/tmp/proj-B","timestamp":1711000001}"#
        let msg = try JSONDecoder().decode(SocketMessage.self, from: json.data(using: .utf8)!)
        if case .stateUpdate(let agent, let state, let message, let model, let path, _) = msg {
            XCTAssertEqual(agent, "proj-B")
            XCTAssertEqual(state, .researching)
            XCTAssertEqual(message, "reading files")
            XCTAssertEqual(model, "gpt4o")
            XCTAssertEqual(path, "/tmp/proj-B")
        } else {
            XCTFail("Expected stateUpdate")
        }
    }

    func testDecodeStateUpdateWithoutOptionalFields() throws {
        // model, path are optional — should decode fine without them
        let json = #"{"state":"writing","message":"editing","agent":"proj-A","timestamp":100}"#
        let msg = try JSONDecoder().decode(SocketMessage.self, from: json.data(using: .utf8)!)
        if case .stateUpdate(let agent, let state, let message, let model, let path, _) = msg {
            XCTAssertEqual(agent, "proj-A")
            XCTAssertEqual(state, .writing)
            XCTAssertEqual(message, "editing")
            XCTAssertNil(model)
            XCTAssertNil(path)
        } else {
            XCTFail("Expected stateUpdate")
        }
    }

    func testJsonLineTermination() throws {
        let msg = SocketMessage.stateUpdate(agent: "a", state: .idle, message: nil, timestamp: 0)
        let line = try msg.toJSONLine()
        XCTAssertTrue(line.hasSuffix("\n"))
        XCTAssertFalse(line.dropLast().contains("\n"))
    }

    func testDescriptionUpdateRoundTrip() throws {
        let msg = SocketMessage.descriptionUpdate(agent: "proj-A", message: "editing main.swift", timestamp: 1711000002)
        let data = try JSONEncoder().encode(msg)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(json["command"] as? String, "descriptionUpdate")
        XCTAssertEqual(json["agent"] as? String, "proj-A")
        XCTAssertEqual(json["message"] as? String, "editing main.swift")

        let decoded = try JSONDecoder().decode(SocketMessage.self, from: data)
        if case .descriptionUpdate(let agent, let message, _) = decoded {
            XCTAssertEqual(agent, "proj-A")
            XCTAssertEqual(message, "editing main.swift")
        } else {
            XCTFail("Expected descriptionUpdate")
        }
    }

    func testStatusResponseRoundTrip() throws {
        let agents: [[String: String]] = [
            ["agent": "proj-A", "state": "writing", "message": "editing auth.swift", "lastSeen": "2024-03-21T10:00:00Z"],
            ["agent": "proj-B", "state": "idle", "lastSeen": "2024-03-21T09:30:00Z"]
        ]
        let msg = SocketMessage.statusResponse(agents: agents)
        let data = try JSONEncoder().encode(msg)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(json["command"] as? String, "statusResponse")
        let agentsArray = json["agents"] as? [[String: String]]
        XCTAssertEqual(agentsArray?.count, 2)

        let decoded = try JSONDecoder().decode(SocketMessage.self, from: data)
        if case .statusResponse(let decodedAgents) = decoded {
            XCTAssertEqual(decodedAgents.count, 2)
            XCTAssertEqual(decodedAgents[0]["agent"], "proj-A")
        } else {
            XCTFail("Expected statusResponse")
        }
    }

    func testStateResponseRoundTrip() throws {
        let msg = SocketMessage.stateResponse(warnings: ["⚠️ model missing"])
        let data = try JSONEncoder().encode(msg)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual(json["command"] as? String, "stateResponse")
        XCTAssertEqual(json["warnings"] as? [String], ["⚠️ model missing"])

        let decoded = try JSONDecoder().decode(SocketMessage.self, from: data)
        if case .stateResponse(let warnings) = decoded {
            XCTAssertEqual(warnings, ["⚠️ model missing"])
        } else {
            XCTFail("Expected stateResponse")
        }
    }

    func testStateResponseEmptyWarnings() throws {
        let json = #"{"command":"stateResponse","warnings":[]}"#
        let decoded = try JSONDecoder().decode(SocketMessage.self, from: json.data(using: .utf8)!)
        if case .stateResponse(let warnings) = decoded {
            XCTAssertTrue(warnings.isEmpty)
        } else {
            XCTFail("Expected stateResponse")
        }
    }

    // MARK: - Legacy register decode (backward compat)

    func testLegacyRegisterDecode() throws {
        let json = #"{"command":"register","agent":"proj-A","name":"test","timestamp":1711000000}"#
        let msg = try JSONDecoder().decode(SocketMessage.self, from: json.data(using: .utf8)!)
        if case .register(let agent, let name, _, _, _) = msg {
            XCTAssertEqual(agent, "proj-A")
            XCTAssertEqual(name, "test")
        } else {
            XCTFail("Expected register")
        }
    }
}
