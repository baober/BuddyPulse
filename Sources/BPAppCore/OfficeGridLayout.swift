import Foundation

/// Grid layout calculator for the office cubicle view.
public enum OfficeGridLayout {
    public static let columns = 3

    public static func rows(for agentCount: Int) -> Int {
        if agentCount == 0 { return 2 }
        if agentCount == 1 { return 1 }
        return (agentCount + columns - 1) / columns
    }

    public static func totalSlots(for agentCount: Int) -> Int {
        if agentCount == 0 { return 6 }
        if agentCount == 1 { return 1 }
        return rows(for: agentCount) * columns
    }
}
