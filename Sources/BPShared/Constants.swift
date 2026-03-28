import Foundation

public enum BPConstants {
    /// Socket path with UID isolation: /tmp/buddypulse-$UID.sock
    public static var socketPath: String {
        "/tmp/buddypulse-\(getuid()).sock"
    }

    /// Default offline timeout in seconds (15 minutes).
    public static let defaultOfflineTimeout: TimeInterval = 15 * 60

    /// Default log retention in days.
    public static let defaultLogRetentionDays: Int = 7

    /// App data directory.
    public static var appSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BuddyPulse")
    }

    /// Version string — single source of truth is Info.plist.
    /// At runtime, App reads from Bundle; CLI falls back to this compiled default.
    public static let version: String = {
        // App context: read from main bundle's Info.plist
        if let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            return v
        }
        // CLI context: compiled-in fallback (keep in sync with Info.plist)
        return "1.0.2"
    }()
    public static var configPath: URL { appSupportDirectory.appendingPathComponent("config.json") }
    public static var historyDBPath: String { appSupportDirectory.appendingPathComponent("history.db").path }

    /// Path for the agent registry snapshot (JSON file persisted across app restarts).
    public static var snapshotPath: String { appSupportDirectory.appendingPathComponent("agents-snapshot.json").path }
}
