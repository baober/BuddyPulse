import AppKit
import BPAppCore
import Combine

/// Floating settings panel with stepper controls for timeout/log retention,
/// always-on-top checkbox, and log export button.
class SettingsPanel: NSPanel {
    private let settings: Settings
    private let onExport: () -> Void
    private var cancellables = Set<AnyCancellable>()
    
    // UI Controls
    private let timeoutStepper = NSStepper()
    private let timeoutField = NSTextField(labelWithString: "15")
    private let alwaysOnTopCheckbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let retentionStepper = NSStepper()
    private let retentionField = NSTextField(labelWithString: "7")
    
    init(settings: Settings, onExport: @escaping () -> Void) {
        self.settings = settings
        self.onExport = onExport
        
        let contentRect = NSRect(x: 0, y: 0, width: 300, height: 220)
        super.init(contentRect: contentRect,
                   styleMask: [.titled, .closable, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        
        title = "偏好设置"
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = false
        level = .floating
        isReleasedWhenClosed = false
        
        setupUI()
        bindSettings()
    }
    
    private func setupUI() {
        guard let contentView = contentView else { return }
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        
        let pad: CGFloat = 20
        let labelW: CGFloat = 80
        let controlW: CGFloat = 60
        let stepperW: CGFloat = 19
        let unitW: CGFloat = 40
        let rowH: CGFloat = 24
        let rowSpacing: CGFloat = 20
        
        // Row 1: 离线超时
        let timeoutLabel = NSTextField(labelWithString: "离线超时:")
        timeoutLabel.frame = NSRect(x: pad, y: contentView.bounds.height - pad - rowH - 10,
                                    width: labelW, height: rowH)
        contentView.addSubview(timeoutLabel)
        
        timeoutStepper.minValue = 1
        timeoutStepper.maxValue = 120
        timeoutStepper.increment = 1
        timeoutStepper.target = self
        timeoutStepper.action = #selector(timeoutStepperChanged(_:))
        timeoutStepper.frame = NSRect(x: timeoutLabel.frame.maxX + 8,
                                      y: timeoutLabel.frame.minY,
                                      width: stepperW, height: rowH)
        contentView.addSubview(timeoutStepper)
        
        timeoutField.alignment = .center
        timeoutField.frame = NSRect(x: timeoutStepper.frame.maxX + 4,
                                    y: timeoutLabel.frame.minY,
                                    width: controlW, height: rowH)
        contentView.addSubview(timeoutField)
        
        let timeoutUnitLabel = NSTextField(labelWithString: "分钟")
        timeoutUnitLabel.frame = NSRect(x: timeoutField.frame.maxX + 4,
                                        y: timeoutLabel.frame.minY,
                                        width: unitW, height: rowH)
        contentView.addSubview(timeoutUnitLabel)
        
        // Row 2: 窗口置顶
        let alwaysOnTopLabel = NSTextField(labelWithString: "窗口置顶:")
        alwaysOnTopLabel.frame = NSRect(x: pad,
                                        y: timeoutLabel.frame.minY - rowH - rowSpacing,
                                        width: labelW, height: rowH)
        contentView.addSubview(alwaysOnTopLabel)
        
        alwaysOnTopCheckbox.target = self
        alwaysOnTopCheckbox.action = #selector(alwaysOnTopChanged(_:))
        alwaysOnTopCheckbox.frame = NSRect(x: alwaysOnTopLabel.frame.maxX + 8,
                                           y: alwaysOnTopLabel.frame.minY,
                                           width: 20, height: rowH)
        contentView.addSubview(alwaysOnTopCheckbox)
        
        // Row 3: 日志保留
        let retentionLabel = NSTextField(labelWithString: "日志保留:")
        retentionLabel.frame = NSRect(x: pad,
                                      y: alwaysOnTopLabel.frame.minY - rowH - rowSpacing,
                                      width: labelW, height: rowH)
        contentView.addSubview(retentionLabel)
        
        retentionStepper.minValue = 1
        retentionStepper.maxValue = 365
        retentionStepper.increment = 1
        retentionStepper.target = self
        retentionStepper.action = #selector(retentionStepperChanged(_:))
        retentionStepper.frame = NSRect(x: retentionLabel.frame.maxX + 8,
                                        y: retentionLabel.frame.minY,
                                        width: stepperW, height: rowH)
        contentView.addSubview(retentionStepper)
        
        retentionField.alignment = .center
        retentionField.frame = NSRect(x: retentionStepper.frame.maxX + 4,
                                      y: retentionLabel.frame.minY,
                                      width: controlW, height: rowH)
        contentView.addSubview(retentionField)
        
        let retentionUnitLabel = NSTextField(labelWithString: "天")
        retentionUnitLabel.frame = NSRect(x: retentionField.frame.maxX + 4,
                                          y: retentionLabel.frame.minY,
                                          width: unitW, height: rowH)
        contentView.addSubview(retentionUnitLabel)
        
        // Row 4: Buttons
        let buttonW: CGFloat = 80
        let buttonH: CGFloat = 28
        let buttonSpacing: CGFloat = 16
        let totalButtonW = buttonW * 2 + buttonSpacing
        let buttonsX = (contentView.bounds.width - totalButtonW) / 2
        
        let exportButton = NSButton(title: "导出日志", target: self, action: #selector(exportLogs(_:)))
        exportButton.frame = NSRect(x: buttonsX,
                                    y: retentionLabel.frame.minY - buttonH - rowSpacing - 10,
                                    width: buttonW, height: buttonH)
        contentView.addSubview(exportButton)
        
        let closeButton = NSButton(title: "关闭", target: self, action: #selector(closePanel(_:)))
        closeButton.frame = NSRect(x: exportButton.frame.maxX + buttonSpacing,
                                   y: exportButton.frame.minY,
                                   width: buttonW, height: buttonH)
        contentView.addSubview(closeButton)
    }
    
    private func bindSettings() {
        // Initial values
        updateUIFromSettings()
        
        // Observe settings changes
        settings.$offlineTimeout
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateUIFromSettings()
            }
            .store(in: &cancellables)
        
        settings.$alwaysOnTop
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateUIFromSettings()
            }
            .store(in: &cancellables)
        
        settings.$logRetentionDays
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateUIFromSettings()
            }
            .store(in: &cancellables)
    }
    
    private func updateUIFromSettings() {
        let timeoutMinutes = Int(settings.offlineTimeout / 60)
        timeoutStepper.intValue = Int32(timeoutMinutes)
        timeoutField.stringValue = String(timeoutMinutes)
        
        alwaysOnTopCheckbox.state = settings.alwaysOnTop ? .on : .off
        
        retentionStepper.intValue = Int32(settings.logRetentionDays)
        retentionField.stringValue = String(settings.logRetentionDays)
    }
    
    @objc private func timeoutStepperChanged(_ sender: NSStepper) {
        let minutes = Int(sender.intValue)
        settings.offlineTimeout = TimeInterval(minutes * 60)
        settings.save()
        timeoutField.stringValue = String(minutes)
    }
    
    @objc private func alwaysOnTopChanged(_ sender: NSButton) {
        settings.alwaysOnTop = sender.state == .on
        settings.save()
    }
    
    @objc private func retentionStepperChanged(_ sender: NSStepper) {
        let days = Int(sender.intValue)
        settings.logRetentionDays = days
        settings.save()
        retentionField.stringValue = String(days)
    }
    
    @objc private func exportLogs(_ sender: NSButton) {
        onExport()
    }
    
    @objc private func closePanel(_ sender: NSButton) {
        orderOut(nil)
    }
}
