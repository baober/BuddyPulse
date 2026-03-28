import Foundation
import AppKit
import BPShared

/// Manages theme loading, switching, and caching.
class ThemeManager {
    static let shared = ThemeManager()

    /// Posted when the theme changes. Object is the ThemeManager instance.
    static let themeDidChangeNotification = Notification.Name("BPThemeDidChange")

    private(set) var currentTheme: Theme?
    private(set) var currentThemeName: String = "default"
    private var backgroundImage: NSImage?
    private var roomBackgroundImage: NSImage?

    /// UserDefaults key for persisting the selected theme name.
    private static let themeDefaultsKey = "BPSelectedTheme"

    /// Theme directory: ~/Library/Application Support/BuddyPulse/themes/
    static var themesDirectory: URL {
        BPConstants.appSupportDirectory.appendingPathComponent("themes")
    }

    private init() {
        // Restore last selected theme
        if let saved = UserDefaults.standard.string(forKey: Self.themeDefaultsKey) {
            loadTheme(named: saved)
        }
    }

    // MARK: - Theme Loading

    /// Load a theme by name. Pass "default" for built-in theme (nil currentTheme).
    ///
    /// Theme loading supports two modes:
    /// 1. **Full theme**: directory contains `theme.json` — all settings are loaded from JSON.
    /// 2. **Image-only theme**: directory has no `theme.json` — only image assets are scanned
    ///    (background.png, sprites, etc.). Default colors/layout are used for everything else.
    func loadTheme(named name: String) {
        if name == "default" {
            currentTheme = nil
            currentThemeName = "default"
            backgroundImage = nil
            roomBackgroundImage = nil
            persistAndNotify()
            return
        }

        let themeDir = Self.themesDirectory.appendingPathComponent(name)
        let jsonURL = themeDir.appendingPathComponent("theme.json")

        if FileManager.default.fileExists(atPath: jsonURL.path) {
            // Full theme with JSON config
            do {
                let data = try Data(contentsOf: jsonURL)
                let theme = try JSONDecoder().decode(Theme.self, from: data)
                currentTheme = theme
                currentThemeName = name

                // Load background image if specified
                if let bgFile = theme.background?.image {
                    let bgURL = themeDir.appendingPathComponent(bgFile)
                    backgroundImage = NSImage(contentsOf: bgURL)
                } else {
                    backgroundImage = nil
                }

                // Load room background image if specified
                if let roomBgFile = theme.room?.backgroundImage {
                    let roomBgURL = themeDir.appendingPathComponent(roomBgFile)
                    roomBackgroundImage = NSImage(contentsOf: roomBgURL)
                } else {
                    // Auto-scan for common room background file names
                    roomBackgroundImage = scanRoomBackground(in: themeDir)
                }
            } catch {
                NSLog("BuddyPulse: Failed to load theme '\(name)': \(error)")
            }
        } else {
            // Image-only theme — scan directory for known asset files
            currentThemeName = name
            currentTheme = nil
            backgroundImage = nil
            roomBackgroundImage = scanRoomBackground(in: themeDir)

            // Try to load background image (common names)
            let bgCandidates = ["background.png", "background.jpg", "bg.png", "bg.jpg"]
            for candidate in bgCandidates {
                let bgURL = themeDir.appendingPathComponent(candidate)
                if let img = NSImage(contentsOf: bgURL) {
                    backgroundImage = img
                    // Create a minimal theme with background config
                    let bgConfig = Theme.BackgroundConfig(image: candidate, scaleMode: "aspectFill")
                    currentTheme = Theme(
                        name: name,
                        version: "1.0",
                        author: nil,
                        description: nil,
                        background: bgConfig,
                        room: nil,
                        sprites: scanSpriteAssets(in: themeDir),
                        colors: nil
                    )
                    break
                }
            }

            // Even without background, check for sprite assets
            if currentTheme == nil {
                let sprites = scanSpriteAssets(in: themeDir)
                if let sprites, !sprites.isEmpty {
                    currentTheme = Theme(
                        name: name,
                        version: "1.0",
                        author: nil,
                        description: nil,
                        background: nil,
                        room: nil,
                        sprites: sprites,
                        colors: nil
                    )
                }
            }

            if currentTheme == nil {
                NSLog("BuddyPulse: Theme '\(name)' has no theme.json and no recognized assets at \(themeDir.path)")
            }
        }

        persistAndNotify()
    }

    /// Save the selected theme name to UserDefaults and post a notification.
    private func persistAndNotify() {
        UserDefaults.standard.set(currentThemeName, forKey: Self.themeDefaultsKey)
        NotificationCenter.default.post(name: Self.themeDidChangeNotification, object: self)
    }

    /// List available theme names (directories under themes/).
    /// A valid theme directory either contains `theme.json` or recognized image assets.
    func availableThemes() -> [String] {
        var themes = ["default"]
        let dir = Self.themesDirectory

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.isDirectoryKey],
            options: .skipsHiddenFiles
        ) else {
            return themes
        }

        let imageExtensions: Set<String> = ["png", "jpg", "jpeg"]

        for url in contents {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            guard isDir else { continue }

            // Accept if has theme.json
            let jsonPath = url.appendingPathComponent("theme.json").path
            if FileManager.default.fileExists(atPath: jsonPath) {
                themes.append(url.lastPathComponent)
                continue
            }

            // Accept if has any image files (image-only theme)
            if let files = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                let hasImages = files.contains { imageExtensions.contains($0.pathExtension.lowercased()) }
                if hasImages {
                    themes.append(url.lastPathComponent)
                }
            }
        }

        return themes
    }

    // MARK: - Sprite Asset Scanning

    /// Scan a theme directory for sprite sheet assets using common naming conventions.
    /// Returns nil if no sprites found.
    private func scanSpriteAssets(in dir: URL) -> [String: Theme.SpriteConfig]? {
        let fm = FileManager.default
        var sprites: [String: Theme.SpriteConfig] = [:]

        // Known sprite name patterns → (state key, default frameW, default frameH)
        let patterns: [(prefix: String, key: String, w: Int, h: Int)] = [
            ("working",  "working",  230, 144),
            ("idle",     "idle",     230, 144),
            ("error",    "error",    180, 180),
            ("sync",     "sync",     256, 256),
        ]

        for pattern in patterns {
            for ext in ["png", "jpg"] {
                // Try: working-grid.png, working.png
                let candidates = ["\(pattern.prefix)-grid.\(ext)", "\(pattern.prefix).\(ext)"]
                for candidate in candidates {
                    let url = dir.appendingPathComponent(candidate)
                    if fm.fileExists(atPath: url.path) {
                        sprites[pattern.key] = Theme.SpriteConfig(
                            file: candidate,
                            frameWidth: pattern.w,
                            frameHeight: pattern.h,
                            fps: candidate.contains("grid") ? 12 : 1
                        )
                        break
                    }
                }
            }
        }

        return sprites.isEmpty ? nil : sprites
    }

    // MARK: - Theme Properties

    /// Whether using the built-in default theme.
    var isDefaultTheme: Bool { currentTheme == nil }

    /// Get the background image for the current theme.
    var currentBackgroundImage: NSImage? { backgroundImage }

    /// Get state color from current theme, falling back to defaults.
    func stateColor(for state: AgentState) -> NSColor {
        if let theme = currentTheme, let color = theme.color(for: state) {
            return color
        }
        return DefaultThemeColors.color(for: state)
    }

    /// Room configuration from current theme.
    var roomPadding: CGFloat { currentTheme?.roomPadding ?? 8 }
    var roomCornerRadius: CGFloat { currentTheme?.roomCornerRadius ?? 6 }
    var roomBorderWidth: CGFloat { currentTheme?.roomBorderWidth ?? 1 }
    var roomBackgroundAlpha: CGFloat { currentTheme?.roomBackgroundAlpha ?? 0.85 }

    /// Get the room cell background image for the current theme.
    var currentRoomBackgroundImage: NSImage? { roomBackgroundImage }

    /// Room background image content gravity based on theme config.
    var roomBackgroundGravity: CALayerContentsGravity {
        switch currentTheme?.room?.backgroundScaleMode {
        case "aspectFill":  return .resizeAspectFill
        case "aspectFit":   return .resizeAspect
        case "stretch":     return .resize
        default:            return .resize  // stretch by default for room cells
        }
    }

    // MARK: - Room Background Scanning

    /// Scan for common room background image names in a theme directory.
    private func scanRoomBackground(in dir: URL) -> NSImage? {
        let candidates = [
            "room.png", "room.jpg",
            "room-bg.png", "room-bg.jpg",
            "cell.png", "cell.jpg",
            "cell-bg.png", "cell-bg.jpg",
            "panel.png", "panel.jpg",
        ]
        for name in candidates {
            let url = dir.appendingPathComponent(name)
            if let img = NSImage(contentsOf: url) {
                return img
            }
        }
        return nil
    }
}
