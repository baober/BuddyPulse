import Foundation
import Combine
import BPShared

/// Manages user preferences with JSON file persistence.
/// Three settings: offline timeout, always-on-top, log retention days.
public class Settings: ObservableObject {
    @Published public var offlineTimeout: TimeInterval = 15 * 60
    @Published public var alwaysOnTop: Bool = false
    @Published public var logRetentionDays: Int = 7

    private let configURL: URL

    /// Initialize with custom directory (for testing) or default app support dir.
    public init(directory: URL? = nil) {
        let dir = directory ?? BPConstants.appSupportDirectory
        self.configURL = dir.appendingPathComponent("config.json")
        load()
    }

    /// Save current settings to disk.
    public func save() {
        let data = ConfigData(
            offlineTimeout: offlineTimeout,
            alwaysOnTop: alwaysOnTop,
            logRetentionDays: logRetentionDays
        )
        do {
            let dir = configURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let json = try encoder.encode(data)
            try json.write(to: configURL)
        } catch {
            NSLog("BuddyPulse: Failed to save settings: \(error)")
        }
    }

    /// Load settings from disk. Falls back to defaults if file missing or corrupt.
    public func load() {
        guard let data = try? Data(contentsOf: configURL),
              let config = try? JSONDecoder().decode(ConfigData.self, from: data) else {
            return // Keep defaults
        }
        offlineTimeout = config.offlineTimeout
        alwaysOnTop = config.alwaysOnTop
        logRetentionDays = config.logRetentionDays
    }

    private struct ConfigData: Codable {
        var offlineTimeout: TimeInterval
        var alwaysOnTop: Bool
        var logRetentionDays: Int
    }
}
