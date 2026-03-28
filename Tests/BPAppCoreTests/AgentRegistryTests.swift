import XCTest
@testable import BPAppCore
@testable import BPShared

final class AgentRegistryTests: XCTestCase {

    func testRegisterAndLookup() {
        let registry = AgentRegistry()
        registry.register(agent: "proj-A", name: "Test Project")
        XCTAssertEqual(registry.count, 1)
        let info = registry.agent(id: "proj-A")
        XCTAssertNotNil(info)
        XCTAssertEqual(info?.name, "Test Project")
        XCTAssertEqual(info?.state, .idle)
    }

    func testUpdateState() {
        let registry = AgentRegistry()
        registry.register(agent: "proj-A", name: nil)
        registry.updateState(agent: "proj-A", state: .writing, message: "editing file")
        let info = registry.agent(id: "proj-A")
        XCTAssertEqual(info?.state, .writing)
        XCTAssertEqual(info?.message, "editing file")
    }

    func testUnregister() {
        let registry = AgentRegistry()
        registry.register(agent: "proj-A", name: nil)
        registry.unregister(agent: "proj-A")
        XCTAssertEqual(registry.count, 0)
        XCTAssertNil(registry.agent(id: "proj-A"))
    }

    func testOfflineTimeout() {
        let registry = AgentRegistry()
        registry.register(agent: "proj-A", name: nil)
        registry.setLastSeen(agent: "proj-A", date: Date().addingTimeInterval(-1000))
        registry.checkOfflineAgents(timeout: 60)
        XCTAssertEqual(registry.agent(id: "proj-A")?.state, .offline)
    }

    func testMaxAgents() {
        let registry = AgentRegistry()
        for i in 0..<36 {
            registry.register(agent: "proj-\(i)", name: nil)
        }
        XCTAssertEqual(registry.count, 36)
        registry.register(agent: "proj-36", name: nil)
        XCTAssertEqual(registry.count, 36)
        XCTAssertNil(registry.agent(id: "proj-36"))
    }

    func testAllAgentsSorted() {
        let registry = AgentRegistry()
        registry.register(agent: "charlie", name: nil)
        registry.register(agent: "alpha", name: nil)
        registry.register(agent: "bravo", name: nil)
        let all = registry.allAgents
        XCTAssertEqual(all.map(\.id), ["alpha", "bravo", "charlie"])
    }

    // MARK: - Upsert (path + model) Tests

    func testUpsertFirstAgent() {
        let registry = AgentRegistry()
        let id = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        XCTAssertEqual(id, "proj-A")
        XCTAssertEqual(registry.count, 1)
        XCTAssertEqual(registry.agent(id: "proj-A")?.model, "claude4.6")
        XCTAssertEqual(registry.agent(id: "proj-A")?.path, "/tmp/proj-A")
    }

    func testUpsertSamePathModelReusesAgent() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Same path+model should reuse same agent")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpsertDifferentModelCreatesNewAgent() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "gpt4o")
        XCTAssertNotEqual(id1, id2, "Different model should create a new agent")
        XCTAssertEqual(registry.count, 2)
        XCTAssertEqual(id1, "proj-A")
        XCTAssertEqual(id2, "proj-A02")
    }

    func testUpsertDifferentPathsSameProjectModelReuses() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "project_name", path: "/tmp/one/project_name", model: "claude4.6")
        // Same project name + model but different path — should reuse (cwd drift tolerance)
        let id2 = registry.upsertAgent(project: "project_name", path: "/tmp/two/project_name", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Same project+model should reuse even with different paths")
        XCTAssertEqual(registry.count, 1)
        // Path should be updated to the latest
        XCTAssertEqual(registry.agent(id: id1)?.path, "/tmp/two/project_name")
    }

    func testUpsertDifferentPathsDifferentModelCreatesSeparate() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "project_name", path: "/tmp/one/project_name", model: "claude4.6")
        // Different model → should be a different agent even with same project
        let id2 = registry.upsertAgent(project: "project_name", path: "/tmp/two/project_name", model: "gpt4o")
        XCTAssertNotEqual(id1, id2, "Different models should create separate agents")
        XCTAssertEqual(registry.count, 2)
    }

    func testUpsertModelEmptyMerge() {
        let registry = AgentRegistry()
        // First report: no model
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        XCTAssertEqual(registry.count, 1)
        XCTAssertNil(registry.agent(id: id1)?.model)

        // Second report: supplies model → should merge into the same agent
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "kimi")
        XCTAssertEqual(id1, id2, "Should merge model into existing no-model agent")
        XCTAssertEqual(registry.count, 1)
        XCTAssertEqual(registry.agent(id: id1)?.model, "kimi")
    }

    func testUpsertBothNoModelReusesAgent() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        XCTAssertEqual(id1, id2, "Same path, both no model → reuse agent")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpdateStateAutoRegisters() {
        let registry = AgentRegistry()
        // No prior registration — updateState should auto-register
        registry.updateState(agent: "proj-A", state: .writing, message: "editing", model: "claude4.6", path: "/tmp/proj-A")
        XCTAssertEqual(registry.count, 1)
        XCTAssertEqual(registry.agent(id: "proj-A")?.state, .writing)
        XCTAssertEqual(registry.agent(id: "proj-A")?.model, "claude4.6")
    }

    func testMultipleSameModelReportsDedups() {
        let registry = AgentRegistry()
        // Simulate consecutive state updates from same model
        let id1 = registry.upsertAgent(project: "mp_writer", path: "/Users/dev/mp_writer", model: "claude4.6")
        registry.updateState(agent: id1, state: .researching, message: "reading code")

        let id2 = registry.upsertAgent(project: "mp_writer", path: "/Users/dev/mp_writer", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Same path+model → reuse")
        XCTAssertEqual(registry.count, 1)

        let id3 = registry.upsertAgent(project: "mp_writer", path: "/Users/dev/mp_writer", model: "claude4.6")
        XCTAssertEqual(id1, id3, "Still reuse")
        XCTAssertEqual(registry.count, 1)
    }

    func testRegistrationWarningForMissingModel() {
        let registry = AgentRegistry()
        registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        let warnings = registry.registrationWarnings(agent: "proj-A")
        XCTAssertFalse(warnings.isEmpty, "Should warn about missing model")
        XCTAssertTrue(warnings.first?.contains("model missing") == true)
    }

    func testNoWarningWhenModelSet() {
        let registry = AgentRegistry()
        registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        let warnings = registry.registrationWarnings(agent: "proj-A")
        XCTAssertTrue(warnings.isEmpty)
    }

    // MARK: - Offline Agent Reclaim Tests

    func testOfflineAgentReclaimedBySameProjectModel() {
        let registry = AgentRegistry()
        // First session: agent registers and goes offline
        let id1 = registry.upsertAgent(project: "BuddyPulse", path: "/Users/jr/git/BuddyPulse", model: "claude4.6")
        registry.updateState(agent: id1, state: .researching, message: "reading code")
        registry.setLastSeen(agent: id1, date: Date().addingTimeInterval(-1000))
        registry.checkOfflineAgents(timeout: 60)
        XCTAssertEqual(registry.agent(id: id1)?.state, .offline)

        // Second session: same project+model but possibly different path (cwd drift)
        let id2 = registry.upsertAgent(project: "BuddyPulse", path: "/Users/jr/git/BuddyPulse", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Offline agent should be reclaimed by same project+model")
        XCTAssertEqual(registry.count, 1, "Should NOT create a duplicate card")
    }

    func testOfflineAgentReclaimedWithDriftedPath() {
        let registry = AgentRegistry()
        // First session with one path
        let id1 = registry.upsertAgent(project: "BuddyPulse", path: "/Users/jr/git/BuddyPulse", model: "claude4.6")
        registry.updateState(agent: id1, state: .writing, message: "editing")
        registry.setLastSeen(agent: id1, date: Date().addingTimeInterval(-1000))
        registry.checkOfflineAgents(timeout: 60)

        // Second session: same project+model but DIFFERENT path (cwd drift)
        let id2 = registry.upsertAgent(project: "BuddyPulse", path: "/Users/jr/git/BuddyPulse/.codebuddy", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Should reclaim offline agent even with drifted path")
        XCTAssertEqual(registry.count, 1)
    }

    func testIdleAgentReclaimedBySameProject() {
        let registry = AgentRegistry()
        // Agent finishes (idle state)
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        registry.updateState(agent: id1, state: .idle, message: "done")

        // New session reconnects — should reclaim the idle agent
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Idle agent should be reclaimed")
        XCTAssertEqual(registry.count, 1)
    }

    func testActiveAgentNotReclaimedByDifferentModel() {
        let registry = AgentRegistry()
        // Active agent
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "claude4.6")
        registry.updateState(agent: id1, state: .writing, message: "editing")

        // Different model comes in → should create a new agent
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: "gpt4o")
        XCTAssertNotEqual(id1, id2, "Different model should create new agent")
        XCTAssertEqual(registry.count, 2)
    }

    func testReclaimOfflineProjectWithNoModel() {
        let registry = AgentRegistry()
        // First session: no model
        let id1 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        registry.updateState(agent: id1, state: .writing, message: "editing")
        registry.setLastSeen(agent: id1, date: Date().addingTimeInterval(-1000))
        registry.checkOfflineAgents(timeout: 60)

        // Second session: still no model but same project
        let id2 = registry.upsertAgent(project: "proj-A", path: "/tmp/proj-A", model: nil)
        XCTAssertEqual(id1, id2, "Should reclaim offline agent with same project even without model")
        XCTAssertEqual(registry.count, 1)
    }

    // MARK: - Path Normalization Tests

    func testNormalizePathTrailingSlash() {
        XCTAssertEqual(
            AgentRegistry.normalizePath("/tmp/one/folder/"),
            AgentRegistry.normalizePath("/tmp/one/folder"),
            "Trailing slash should be ignored"
        )
    }

    func testNormalizePathBackslash() {
        XCTAssertEqual(
            AgentRegistry.normalizePath("\\tmp\\one\\folder"),
            AgentRegistry.normalizePath("/tmp/one/folder"),
            "Backslashes should be treated as forward slashes"
        )
    }

    func testNormalizePathCaseInsensitive() {
        XCTAssertEqual(
            AgentRegistry.normalizePath("/Tmp/One/Folder"),
            AgentRegistry.normalizePath("/tmp/one/folder"),
            "Path comparison should be case-insensitive"
        )
    }

    func testNormalizePathConsecutiveSlashes() {
        XCTAssertEqual(
            AgentRegistry.normalizePath("/tmp//one///folder"),
            AgentRegistry.normalizePath("/tmp/one/folder"),
            "Consecutive slashes should be collapsed"
        )
    }

    func testNormalizePathWhitespace() {
        XCTAssertEqual(
            AgentRegistry.normalizePath("  /tmp/proj  "),
            AgentRegistry.normalizePath("/tmp/proj"),
            "Leading/trailing whitespace should be trimmed"
        )
    }

    func testNormalizePathRootSlashPreserved() {
        XCTAssertEqual(AgentRegistry.normalizePath("/"), "/", "Root slash should be preserved")
    }

    func testNormalizePathMixedDirtyPath() {
        // Combines: backslash + trailing slash + case + consecutive slashes
        XCTAssertEqual(
            AgentRegistry.normalizePath("\\Tmp\\\\One///Folder/"),
            AgentRegistry.normalizePath("/tmp/one/folder"),
            "Mixed dirty path should normalize correctly"
        )
    }

    // MARK: - Upsert with Path Normalization

    func testUpsertMatchesTrailingSlashPath() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj", path: "/tmp/one/folder/", model: "claude4.6")
        let id2 = registry.upsertAgent(project: "proj", path: "/tmp/one/folder", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Trailing slash path should match same dir")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpsertMatchesBackslashPath() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj", path: "/tmp/one/folder", model: "claude4.6")
        let id2 = registry.upsertAgent(project: "proj", path: "\\tmp\\one\\folder", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Backslash path should match forward-slash path")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpsertMatchesCaseInsensitivePath() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj", path: "/Users/JR/Git/Project", model: "claude4.6")
        let id2 = registry.upsertAgent(project: "proj", path: "/users/jr/git/project", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Case-different paths should match")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpsertNoModelMatchesNormalizedPath() {
        let registry = AgentRegistry()
        let id1 = registry.upsertAgent(project: "proj", path: "/tmp/proj/", model: nil)
        let id2 = registry.upsertAgent(project: "proj", path: "/tmp/proj", model: nil)
        XCTAssertEqual(id1, id2, "No-model agents should also benefit from path normalization")
        XCTAssertEqual(registry.count, 1)
    }

    func testUpsertModelEmptyMergeWithNormalizedPath() {
        let registry = AgentRegistry()
        // First: no model, path with trailing slash
        let id1 = registry.upsertAgent(project: "proj", path: "/tmp/proj/", model: nil)
        // Second: supplies model, path without trailing slash
        let id2 = registry.upsertAgent(project: "proj", path: "/tmp/proj", model: "claude4.6")
        XCTAssertEqual(id1, id2, "Model-empty merge should work with normalized paths")
        XCTAssertEqual(registry.count, 1)
        XCTAssertEqual(registry.agent(id: id1)?.model, "claude4.6")
    }
}
