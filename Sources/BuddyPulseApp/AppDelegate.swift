import AppKit
import BPShared
import BPAppCore
import Combine

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var window: MainWindow!
    var socketServer: SocketServer!
    let registry = AgentRegistry()
    let settings = Settings()
    var historyStore: HistoryStore!
    var offlineTimer: Timer?
    var settingsPanel: SettingsPanel?
    var menuHandler: MenuActionHandler?
    private var cancellables = Set<AnyCancellable>()
    /// The dynamically-populated "主题" submenu.
    private var themeMenu: NSMenu!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Auto-install bp CLI symlink if not present
        installCLIIfNeeded()

        // Initialize history store and cleanup old records
        historyStore = HistoryStore(path: BPConstants.historyDBPath)
        historyStore.cleanup(retentionDays: settings.logRetentionDays)

        // Restore agent snapshot from previous session (agents appear as offline)
        let restored = registry.restoreSnapshot()
        if restored > 0 {
            NSLog("BuddyPulse: Restored \(restored) agent(s) from snapshot")
        }

        // Set Dock icon from app bundle's Resources (copied by bundle.sh)
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let iconImage = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImage
        }

        // Set up application-level main menu (required for SPM executables without Info.plist)
        setupMainMenu()

        // Create window with settings support
        window = MainWindow(registry: registry, settings: settings)
        window.makeKeyAndOrderFront(nil)

        // Activate the app and bring to front
        NSApp.activate(ignoringOtherApps: true)

        // Set up context menu on the grid view
        setupContextMenu()

        // Start socket server with history recording
        socketServer = SocketServer(registry: registry, historyStore: historyStore)
        do {
            try socketServer.start()
        } catch {
            NSLog("BuddyPulse: Failed to start socket server: \(error)")
        }

        // Offline timer: marks agents offline after configured timeout,
        // then auto-removes them after an additional 3-minute grace period.
        offlineTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.registry.checkOfflineAgents(timeout: self.settings.offlineTimeout)
            // Auto-remove agents that have been offline for 3+ minutes
            self.registry.purgeStaleAgents(offlineGracePeriod: self.settings.offlineTimeout + 180)
        }

        // Auto-save snapshot whenever registry changes (debounced via Combine)
        registry.objectWillChange
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.registry.saveSnapshot()
            }
            .store(in: &cancellables)

        // React to always-on-top changes
        settings.$alwaysOnTop
            .receive(on: DispatchQueue.main)
            .sink { [weak self] onTop in
                self?.window.setAlwaysOnTop(onTop)
            }
            .store(in: &cancellables)
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Save agent snapshot before shutdown
        registry.saveSnapshot()
        offlineTimer?.invalidate()
        socketServer?.stop()
        historyStore?.close()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Main Menu

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // -- App menu --
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 BuddyPulse 搭脉", action: #selector(aboutMenuAction), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "偏好设置…", action: #selector(settingsMenuAction), keyEquivalent: ",")
        appMenu.addItem(.separator())

        let servicesMenuItem = NSMenuItem(title: "服务", action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: "服务")
        servicesMenuItem.submenu = servicesMenu
        NSApp.servicesMenu = servicesMenu
        appMenu.addItem(servicesMenuItem)
        appMenu.addItem(.separator())

        appMenu.addItem(withTitle: "隐藏 BuddyPulse", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthersItem = NSMenuItem(title: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)
        appMenu.addItem(withTitle: "全部显示", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 BuddyPulse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // -- Theme menu --
        let themeMenuItem = NSMenuItem()
        themeMenu = NSMenu(title: "主题")
        themeMenu.delegate = self           // Populate dynamically on open
        themeMenuItem.submenu = themeMenu
        mainMenu.addItem(themeMenuItem)

        // -- Window menu --
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenu.addItem(.separator())
        windowMenu.addItem(withTitle: "全部置于前面", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        windowMenuItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    // MARK: - NSMenuDelegate (Theme menu)

    /// Called right before the theme menu opens — rebuild items dynamically.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === themeMenu else { return }
        menu.removeAllItems()

        let themes = ThemeManager.shared.availableThemes()
        let current = ThemeManager.shared.currentThemeName

        for name in themes {
            let displayName = (name == "default") ? "默认主题" : name
            let item = NSMenuItem(title: displayName, action: #selector(switchTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = name
            item.state = (name == current) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let openDirItem = NSMenuItem(title: "打开主题目录…", action: #selector(openThemesDirectory), keyEquivalent: "")
        openDirItem.target = self
        menu.addItem(openDirItem)
    }

    @objc private func switchTheme(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        ThemeManager.shared.loadTheme(named: name)
        // BuildingScene listens to the notification and redraws
    }

    @objc private func openThemesDirectory() {
        let dir = ThemeManager.themesDirectory
        // Ensure the directory exists before opening
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }

    @objc private func aboutMenuAction() {
        showAboutDialog()
    }

    @objc private func settingsMenuAction() {
        showSettingsPanel()
    }

    // MARK: - Context Menu

    private func setupContextMenu() {
        let result = BPContextMenu.createWithHandler(
            onSettings: { [weak self] in self?.showSettingsPanel() },
            onAbout: { [weak self] in self?.showAboutDialog() }
        )
        menuHandler = result.handler
        window.buildingScene.menu = result.menu
    }

    private func showSettingsPanel() {
        if settingsPanel == nil {
            settingsPanel = SettingsPanel(settings: settings, onExport: { [weak self] in
                self?.exportLogs()
            })
        }
        settingsPanel?.center()
        settingsPanel?.makeKeyAndOrderFront(nil)
    }

    private func showAboutDialog() {
        let alert = NSAlert()
        alert.messageText = "BuddyPulse 搭脉"
        alert.informativeText = "版本 \(BPConstants.version)\n\nAI Agent 状态监控工具\n让 Agent 的工作可见、可感知、可追溯。"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "确定")
        alert.runModal()
    }

    // MARK: - CLI Installation

    /// Creates a symlink at ~/.local/bin/bp pointing to the bp binary inside
    /// this .app bundle, but only when no existing bp is found at that path.
    private func installCLIIfNeeded() {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let binDir = home.appendingPathComponent(".local/bin")
        let linkURL = binDir.appendingPathComponent("bp")

        // Only act when the symlink doesn't exist yet
        guard !fm.fileExists(atPath: linkURL.path) else { return }

        // Resolve the bp binary inside the running .app bundle
        let bpInApp = Bundle.main.bundleURL
            .appendingPathComponent("Contents/MacOS/bp")
        guard fm.fileExists(atPath: bpInApp.path) else {
            NSLog("BuddyPulse: bp binary not found in app bundle, skipping CLI install")
            return
        }

        do {
            // Ensure ~/.local/bin/ exists
            try fm.createDirectory(at: binDir, withIntermediateDirectories: true)
            // Create symlink: ~/.local/bin/bp -> BuddyPulse.app/Contents/MacOS/bp
            try fm.createSymbolicLink(at: linkURL, withDestinationURL: bpInApp)
            NSLog("BuddyPulse: Installed CLI symlink at %@", linkURL.path)
        } catch {
            NSLog("BuddyPulse: Failed to install CLI symlink: %@", error.localizedDescription)
        }
    }

    private func exportLogs() {
        let savePanel = NSSavePanel()
        savePanel.title = "导出日志"
        savePanel.nameFieldStringValue = "buddypulse-log"
        savePanel.allowedContentTypes = [.json, .plainText]
        savePanel.allowsOtherFileTypes = true

        let accessory = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 200, height: 28), pullsDown: false)
        accessory.addItems(withTitles: ["JSON (.json)", "Markdown (.md)"])
        savePanel.accessoryView = accessory

        let response = savePanel.runModal()
        guard response == .OK, let url = savePanel.url else { return }

        let format: ExportFormat = accessory.indexOfSelectedItem == 0 ? .json : .markdown
        let events = historyStore.query()
        let content = LogExporter.export(events: events, format: format)

        var finalURL = url
        if format == .json && !url.pathExtension.lowercased().contains("json") {
            finalURL = url.appendingPathExtension("json")
        } else if format == .markdown && !url.pathExtension.lowercased().contains("md") {
            finalURL = url.appendingPathExtension("md")
        }

        do {
            try content.write(to: finalURL, atomically: true, encoding: .utf8)
            let alert = NSAlert()
            alert.messageText = "导出成功"
            alert.informativeText = "日志已保存到:\n\(finalURL.path)"
            alert.alertStyle = .informational
            alert.addButton(withTitle: "确定")
            alert.runModal()
        } catch {
            let alert = NSAlert()
            alert.messageText = "导出失败"
            alert.informativeText = "无法保存日志: \(error.localizedDescription)"
            alert.alertStyle = .warning
            alert.addButton(withTitle: "确定")
            alert.runModal()
        }
    }

}
