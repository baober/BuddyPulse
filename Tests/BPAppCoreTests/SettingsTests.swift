import XCTest
@testable import BPAppCore

final class SettingsTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BPSettingsTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testDefaultValues() {
        let settings = Settings(directory: tempDir)
        XCTAssertEqual(settings.offlineTimeout, 15 * 60)
        XCTAssertFalse(settings.alwaysOnTop)
        XCTAssertEqual(settings.logRetentionDays, 7)
    }

    func testSaveAndLoad() {
        let settings = Settings(directory: tempDir)
        settings.offlineTimeout = 30 * 60
        settings.alwaysOnTop = true
        settings.logRetentionDays = 14
        settings.save()

        let loaded = Settings(directory: tempDir)
        XCTAssertEqual(loaded.offlineTimeout, 30 * 60)
        XCTAssertTrue(loaded.alwaysOnTop)
        XCTAssertEqual(loaded.logRetentionDays, 14)
    }

    func testMissingFileUsesDefaults() {
        let nonexistentDir = tempDir.appendingPathComponent("nonexistent")
        let settings = Settings(directory: nonexistentDir)
        XCTAssertEqual(settings.offlineTimeout, 15 * 60)
        XCTAssertFalse(settings.alwaysOnTop)
        XCTAssertEqual(settings.logRetentionDays, 7)
    }

    func testCorruptedFileUsesDefaults() {
        // Write garbage to config.json
        let configPath = tempDir.appendingPathComponent("config.json")
        try? "not valid json {{{".data(using: .utf8)?.write(to: configPath)

        let settings = Settings(directory: tempDir)
        XCTAssertEqual(settings.offlineTimeout, 15 * 60)
        XCTAssertFalse(settings.alwaysOnTop)
        XCTAssertEqual(settings.logRetentionDays, 7)
    }
}
