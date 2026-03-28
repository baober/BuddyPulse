import AppKit
import BPAppCore

class MainWindow: NSWindow {
    let buildingScene: BuildingScene
    /// Legacy grid view reference for backward compatibility (context menu etc.)
    var officeGridView: NSView { buildingScene }

    init(registry: AgentRegistry, settings: Settings? = nil) {
        buildingScene = BuildingScene(registry: registry)

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        title = "BuddyPulse 搭脉"
        minSize = NSSize(width: 360, height: 450)
        contentView = buildingScene
        isReleasedWhenClosed = false

        // Allow free resizing — dynamic grid adapts to any aspect ratio

        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        isMovableByWindowBackground = true
        collectionBehavior.remove(.fullScreenPrimary)
        center()

        // Apply initial always-on-top setting
        if let settings, settings.alwaysOnTop {
            level = .floating
        }
    }

    /// Toggle always-on-top window level.
    func setAlwaysOnTop(_ value: Bool) {
        level = value ? .floating : .normal
    }
}
