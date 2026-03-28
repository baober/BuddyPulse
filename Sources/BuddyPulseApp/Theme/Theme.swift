import Foundation
import AppKit
import BPShared

// MARK: - Theme Data Model

/// Represents a BuddyPulse visual theme.
/// Default theme is built-in (pure code drawing), custom themes load from theme.json.
struct Theme: Codable {
    let name: String
    let version: String
    let author: String?
    let description: String?

    let background: BackgroundConfig?
    let room: RoomConfig?
    let sprites: [String: SpriteConfig]?
    let colors: [String: String]?

    struct BackgroundConfig: Codable {
        let image: String?
        let scaleMode: String?  // "aspectFill" | "aspectFit"
    }

    struct RoomConfig: Codable {
        let padding: CGFloat?
        let cornerRadius: CGFloat?
        let borderWidth: CGFloat?
        let backgroundAlpha: CGFloat?
        /// Optional background image for each room cell (e.g. a semi-transparent panel).
        let backgroundImage: String?
        /// Scale mode for room background image: "aspectFill" | "aspectFit" | "stretch". Default "stretch".
        let backgroundScaleMode: String?
    }

    struct SpriteConfig: Codable {
        let file: String
        let frameWidth: Int
        let frameHeight: Int
        let fps: Int?
    }

    // MARK: - Computed Properties

    /// Parse hex color string to NSColor.
    func color(for state: AgentState) -> NSColor? {
        guard let hex = colors?[state.rawValue] else { return nil }
        return NSColor.fromHex(hex)
    }

    /// Room configuration with defaults.
    var roomPadding: CGFloat { room?.padding ?? 8 }
    var roomCornerRadius: CGFloat { room?.cornerRadius ?? 6 }
    var roomBorderWidth: CGFloat { room?.borderWidth ?? 1 }
    var roomBackgroundAlpha: CGFloat { room?.backgroundAlpha ?? 0.85 }
}

// MARK: - Default Theme Constants

enum DefaultThemeColors {
    static let skyTop = NSColor(red: 0.08, green: 0.10, blue: 0.22, alpha: 1.0)      // Deep navy
    static let skyBottom = NSColor(red: 0.15, green: 0.20, blue: 0.40, alpha: 1.0)    // Medium blue
    static let building = NSColor(red: 0.23, green: 0.23, blue: 0.29, alpha: 1.0)     // #3A3A4A
    static let buildingLight = NSColor(red: 0.28, green: 0.28, blue: 0.35, alpha: 1.0)
    static let windowFrame = NSColor(red: 0.35, green: 0.35, blue: 0.42, alpha: 1.0)
    static let windowEmpty = NSColor(red: 0.18, green: 0.18, blue: 0.24, alpha: 1.0)
    static let ground = NSColor(red: 0.15, green: 0.16, blue: 0.18, alpha: 1.0)
    static let groundLight = NSColor(red: 0.22, green: 0.23, blue: 0.26, alpha: 1.0)
    static let door = NSColor(red: 0.30, green: 0.22, blue: 0.15, alpha: 1.0)         // Brown
    static let doorFrame = NSColor(red: 0.40, green: 0.35, blue: 0.28, alpha: 1.0)
    static let roofSign = NSColor(red: 0.90, green: 0.85, blue: 0.70, alpha: 1.0)     // Warm white
    static let star = NSColor(red: 1.0, green: 1.0, blue: 0.85, alpha: 0.8)

    /// State colors for default theme.
    static func color(for state: AgentState) -> NSColor {
        switch state {
        case .idle:        return .systemGray
        case .writing:     return .systemGreen
        case .researching: return .systemBlue
        case .executing:   return .systemOrange
        case .syncing:     return .systemPurple
        case .thinking:    return .systemTeal
        case .waiting:     return .systemYellow
        case .error:       return .systemRed
        case .offline:     return NSColor(white: 0.4, alpha: 1.0)
        }
    }
}

// MARK: - NSColor Extension

extension NSColor {
    static func fromHex(_ hex: String) -> NSColor? {
        var hexClean = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if hexClean.hasPrefix("#") { hexClean.removeFirst() }

        var rgb: UInt64 = 0
        guard Scanner(string: hexClean).scanHexInt64(&rgb) else { return nil }

        switch hexClean.count {
        case 6:
            return NSColor(
                red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
                green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
                blue: CGFloat(rgb & 0xFF) / 255.0,
                alpha: 1.0
            )
        case 8:
            return NSColor(
                red: CGFloat((rgb >> 24) & 0xFF) / 255.0,
                green: CGFloat((rgb >> 16) & 0xFF) / 255.0,
                blue: CGFloat((rgb >> 8) & 0xFF) / 255.0,
                alpha: CGFloat(rgb & 0xFF) / 255.0
            )
        default:
            return nil
        }
    }
}
