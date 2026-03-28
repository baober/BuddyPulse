import XCTest
@testable import BPAppCore

final class LogExporterTests: XCTestCase {
    func testJSONExport() {
        let events = [
            HistoryEvent(id: 1, agent: "project-A", state: "writing", message: "editing auth.swift", timestamp: 1711000000),
            HistoryEvent(id: 2, agent: "project-A", state: "executing", message: "running tests", timestamp: 1711000300),
        ]

        let json = LogExporter.export(events: events, format: .json)
        // Should be valid JSON
        let data = json.data(using: .utf8)!
        let parsed = try! JSONSerialization.jsonObject(with: data) as! [[String: Any]]
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed[0]["agent"] as? String, "project-A")
        XCTAssertEqual(parsed[0]["state"] as? String, "writing")
        XCTAssertEqual(parsed[0]["message"] as? String, "editing auth.swift")
        XCTAssertEqual(parsed[1]["state"] as? String, "executing")
        // Timestamp should be ISO8601 string
        XCTAssertNotNil(parsed[0]["timestamp"] as? String)
    }

    func testMarkdownExport() {
        let events = [
            HistoryEvent(id: 1, agent: "project-A", state: "writing", message: "editing auth.swift", timestamp: 1711000000),
            HistoryEvent(id: 2, agent: "project-A", state: "executing", message: "running tests", timestamp: 1711000300),
        ]

        let md = LogExporter.export(events: events, format: .markdown)
        XCTAssertTrue(md.contains("# BuddyPulse 日志导出"))
        XCTAssertTrue(md.contains("## project-A"))
        XCTAssertTrue(md.contains("| 时间 | 状态 | 描述 |"))
        XCTAssertTrue(md.contains("writing"))
        XCTAssertTrue(md.contains("executing"))
        XCTAssertTrue(md.contains("editing auth.swift"))
        XCTAssertTrue(md.contains("running tests"))
    }

    func testEmptyExport() {
        let jsonResult = LogExporter.export(events: [], format: .json)
        XCTAssertEqual(jsonResult, "[\n\n]")

        let mdResult = LogExporter.export(events: [], format: .markdown)
        XCTAssertTrue(mdResult.contains("# BuddyPulse 日志导出"))
        XCTAssertTrue(mdResult.contains("无记录"))
    }
}
