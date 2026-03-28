import AppKit

/// Helper class to hold closure-based menu actions
class MenuActionHandler: NSObject {
    var onSettings: () -> Void
    var onAbout: () -> Void
    
    init(onSettings: @escaping () -> Void, onAbout: @escaping () -> Void) {
        self.onSettings = onSettings
        self.onAbout = onAbout
    }
    
    @objc func showSettings() {
        onSettings()
    }
    
    @objc func showAbout() {
        onAbout()
    }
}

/// Factory for creating the context menu used in OfficeGridView
enum BPContextMenu {
    /// Creates a context menu with Settings and About items
    /// - Parameters:
    ///   - onSettings: Closure called when "偏好设置..." is selected
    ///   - onAbout: Closure called when "关于 BuddyPulse" is selected
    /// - Returns: Configured NSMenu ready to be assigned to a view's menu property
    static func create(
        onSettings: @escaping () -> Void,
        onAbout: @escaping () -> Void
    ) -> NSMenu {
        let handler = MenuActionHandler(onSettings: onSettings, onAbout: onAbout)
        
        let menu = NSMenu()
        
        let settingsItem = NSMenuItem(
            title: "偏好设置...",
            action: #selector(MenuActionHandler.showSettings),
            keyEquivalent: ","
        )
        settingsItem.target = handler
        settingsItem.representedObject = handler
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let aboutItem = NSMenuItem(
            title: "关于 BuddyPulse",
            action: #selector(MenuActionHandler.showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = handler
        aboutItem.representedObject = handler
        menu.addItem(aboutItem)
        
        return menu
    }
    
    /// Creates a context menu with a retained handler to prevent premature deallocation.
    /// Use this when assigning to a view that doesn't retain its menu's targets.
    /// - Parameters:
    ///   - onSettings: Closure called when "偏好设置..." is selected
    ///   - onAbout: Closure called when "关于 BuddyPulse" is selected
    /// - Returns: Tuple of (menu, handler) - you must retain the handler
    static func createWithHandler(
        onSettings: @escaping () -> Void,
        onAbout: @escaping () -> Void
    ) -> (menu: NSMenu, handler: MenuActionHandler) {
        let handler = MenuActionHandler(onSettings: onSettings, onAbout: onAbout)
        
        let menu = NSMenu()
        
        let settingsItem = NSMenuItem(
            title: "偏好设置...",
            action: #selector(MenuActionHandler.showSettings),
            keyEquivalent: ","
        )
        settingsItem.target = handler
        menu.addItem(settingsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let aboutItem = NSMenuItem(
            title: "关于 BuddyPulse",
            action: #selector(MenuActionHandler.showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = handler
        menu.addItem(aboutItem)
        
        return (menu, handler)
    }
}
