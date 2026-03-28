import AppKit
import BPShared
import BPAppCore
import Combine

/// A single cell in the pure-grid scene, showing an Agent's animation, identity, and status.
///
/// ## Layout (3-Row Design):
/// ```
/// ┌───────────────────────────────┐
/// │  L0: roomBgLayer (背景图)      │
/// │  L1: windowGlow (状态色柔光)    │
/// ├───────────────────────────────┤
/// │  Image Area (40% height)       │
/// │  ┌─────────────────────────┐  │
/// │  │   GeometricAnimator     │  │
/// │  │   (circle animation)    │  │
/// │  └─────────────────────────┘  │
/// ├─ separatorLayer (1px) ────────┤
/// │  Text Area (60% height)        │
/// │         ↕ 4pt top padding                │
/// │  Row1: agentID (centered, larger font)   │
/// │         ↕ 4pt gap                        │
/// │  Row2: model (left)   ●状态 (right)      │
/// │         ↕ 2pt gap                        │
/// │  Row3: message (full width, multi-line)  │
/// ├───────────────────────────────┤
/// │  Edge Glow (2px, bottom)       │
/// └───────────────────────────────┘
/// ```
class RoomCell: NSView {
    private let agentInfo: AgentInfo
    private var cancellables = Set<AnyCancellable>()

    // Visual layers (bottom → top)
    private let roomBgLayer = CALayer()        // L0: Theme room background image
    private let windowGlow = CALayer()         // L1: State-colored soft overlay
    private let borderLayer = CALayer()        // L2: Border (hidden when bg image present)
    private let separatorLayer = CALayer()     // L3: Divider between image/text areas
    private let edgeGlowLayer = CAGradientLayer()  // L4: Bottom edge glow

    // Sub-views
    private let animationView: GeometricAnimator
    private let nameLabel = NSTextField(labelWithString: "")     // Agent ID
    private let modelLabel = NSTextField(labelWithString: "")    // LLM model name
    private let subtitleLabel = NSTextField(labelWithString: "")  // State badge (● 编码中)
    private let messageLabel = NSTextField(labelWithString: "")   // Current message

    /// Design reference width for scaling calculations.
    static let designWidth: CGFloat = 80

    /// Image area fraction (40% — give more room to 3-row text area)
    private let imageAreaFraction: CGFloat = 0.40

    init(agentInfo: AgentInfo) {
        self.agentInfo = agentInfo
        self.animationView = GeometricAnimator()

        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.cornerRadius = 6

        // L0: Room background image layer
        roomBgLayer.contentsGravity = .resize
        roomBgLayer.masksToBounds = true
        roomBgLayer.cornerRadius = 6
        layer?.addSublayer(roomBgLayer)
        applyRoomBackground()

        // L1: Window glow effect — state-colored soft background
        windowGlow.cornerRadius = 6
        windowGlow.opacity = 0.0
        layer?.addSublayer(windowGlow)

        // L2: Border (fallback when no bg image)
        borderLayer.borderWidth = 1
        borderLayer.borderColor = NSColor(red: 0.35, green: 0.35, blue: 0.42, alpha: 1.0).cgColor
        borderLayer.cornerRadius = 6
        layer?.addSublayer(borderLayer)

        // L3: Separator between image and text areas
        separatorLayer.backgroundColor = NSColor.white.withAlphaComponent(0.10).cgColor
        layer?.addSublayer(separatorLayer)

        // L4: Edge glow (bottom status light strip)
        edgeGlowLayer.startPoint = CGPoint(x: 0.5, y: 0.0)  // bottom
        edgeGlowLayer.endPoint = CGPoint(x: 0.5, y: 1.0)    // fade upward
        edgeGlowLayer.cornerRadius = 6
        edgeGlowLayer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]  // bottom corners only
        edgeGlowLayer.opacity = 0.0
        layer?.addSublayer(edgeGlowLayer)

        // Listen for theme changes
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeDidChange),
            name: ThemeManager.themeDidChangeNotification, object: nil
        )

        // Setup views
        setupLabels()
        addSubview(animationView)
        addSubview(nameLabel)
        addSubview(modelLabel)
        addSubview(subtitleLabel)
        addSubview(messageLabel)

        // Observe state changes
        agentInfo.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateState(state)
            }
            .store(in: &cancellables)

        agentInfo.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] msg in
                self?.messageLabel.stringValue = msg ?? ""
            }
            .store(in: &cancellables)

        agentInfo.$model
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.updateState(self.agentInfo.state)
            }
            .store(in: &cancellables)

        updateState(agentInfo.state)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    @objc private func themeDidChange() {
        applyRoomBackground()
        needsLayout = true
    }

    /// Apply room background image from the current theme.
    private func applyRoomBackground() {
        let tm = ThemeManager.shared
        if let bgImg = tm.currentRoomBackgroundImage {
            roomBgLayer.contents = bgImg
            roomBgLayer.contentsGravity = tm.roomBackgroundGravity
            roomBgLayer.isHidden = false
            // When we have a room background, don't draw the default border
            borderLayer.borderWidth = 0
        } else {
            roomBgLayer.contents = nil
            roomBgLayer.isHidden = true
            borderLayer.borderWidth = 1
            borderLayer.borderColor = NSColor(red: 0.35, green: 0.35, blue: 0.42, alpha: 1.0).cgColor
        }
    }

    // MARK: - Setup

    private func setupLabels() {
        // Row 1 — Agent ID: full width, centered, slightly larger, semibold monospace
        nameLabel.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
        nameLabel.textColor = NSColor.white.withAlphaComponent(0.92)
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.alignment = .center
        nameLabel.backgroundColor = .clear
        nameLabel.isBezeled = false
        nameLabel.isEditable = false

        // Row 2 left — Model label: left aligned, regular monospace
        modelLabel.font = NSFont.monospacedSystemFont(ofSize: 8, weight: .regular)
        modelLabel.textColor = NSColor.white.withAlphaComponent(0.55)
        modelLabel.lineBreakMode = .byTruncatingTail
        modelLabel.alignment = .left
        modelLabel.backgroundColor = .clear
        modelLabel.isBezeled = false
        modelLabel.isEditable = false

        // Row 2 right — State badge: right aligned, medium monospace
        subtitleLabel.font = NSFont.monospacedSystemFont(ofSize: 7, weight: .medium)
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.alignment = .right
        subtitleLabel.backgroundColor = .clear
        subtitleLabel.isBezeled = false
        subtitleLabel.isEditable = false

        // Row 3 — Message: full width, left aligned, multi-line wrap
        messageLabel.font = .systemFont(ofSize: 7)
        messageLabel.textColor = NSColor.white.withAlphaComponent(0.50)
        messageLabel.lineBreakMode = .byWordWrapping
        messageLabel.maximumNumberOfLines = 3
        messageLabel.alignment = .left
        messageLabel.backgroundColor = .clear
        messageLabel.isBezeled = false
        messageLabel.isEditable = false
        messageLabel.cell?.wraps = true
        messageLabel.cell?.isScrollable = false
    }

    // MARK: - State

    private func updateState(_ state: AgentState) {
        let color = DefaultThemeColors.color(for: state)
        let isActive = state != .offline

        // Agent ID
        nameLabel.stringValue = agentInfo.id

        // Model label
        if let model = agentInfo.model, !model.isEmpty {
            modelLabel.stringValue = model
            modelLabel.isHidden = false
        } else {
            modelLabel.stringValue = ""
            modelLabel.isHidden = true
        }

        // Subtitle: state dot + name
        subtitleLabel.stringValue = "● \(state.displayName)"
        subtitleLabel.textColor = color

        // Window glow: state-colored soft radiance
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        windowGlow.backgroundColor = color.withAlphaComponent(0.12).cgColor
        windowGlow.opacity = isActive ? 1.0 : 0.0
        CATransaction.commit()

        // Edge glow: bottom status light strip
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        edgeGlowLayer.colors = [
            color.withAlphaComponent(0.55).cgColor,
            color.withAlphaComponent(0.0).cgColor,
        ]
        edgeGlowLayer.opacity = isActive ? 1.0 : 0.0
        CATransaction.commit()

        // Separator visibility: show for active, dim for offline
        separatorLayer.opacity = isActive ? 1.0 : 0.3

        // Animate
        animationView.animate(state: state)

        // Active cell micro-breathing on background
        if isActive {
            if roomBgLayer.animation(forKey: "breathe") == nil && !roomBgLayer.isHidden {
                let breathe = CABasicAnimation(keyPath: "opacity")
                breathe.fromValue = 0.92
                breathe.toValue = 1.0
                breathe.duration = 3.0
                breathe.autoreverses = true
                breathe.repeatCount = .infinity
                breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                roomBgLayer.add(breathe, forKey: "breathe")
            }
        } else {
            roomBgLayer.removeAnimation(forKey: "breathe")
            roomBgLayer.opacity = state == .offline ? 0.6 : 1.0
        }
    }

    // MARK: - Layout

    /// Clamp a font size within sensible min/max bounds.
    private func clampedFontSize(base: CGFloat, scale: CGFloat, min minSize: CGFloat, max maxSize: CGFloat) -> CGFloat {
        return Swift.min(maxSize, Swift.max(minSize, base * scale))
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        let h = bounds.height
        let scale = w / Self.designWidth
        let pad: CGFloat = Swift.max(2, 3 * scale)

        // --- Background layers fill entire cell ---
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        roomBgLayer.frame = bounds
        windowGlow.frame = bounds
        borderLayer.frame = bounds
        CATransaction.commit()

        // --- Image Area (top 40%) ---
        let imageAreaH = h * imageAreaFraction
        let textAreaH = h - imageAreaH

        // Animation view fills the image area with padding
        let animPad: CGFloat = 2
        animationView.frame = NSRect(
            x: animPad,
            y: textAreaH,  // NSView: y=0 is bottom, text area is at bottom
            width: w - 2 * animPad,
            height: imageAreaH
        )

        // --- Separator (1px between image and text areas) ---
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        separatorLayer.frame = CGRect(
            x: pad,
            y: textAreaH,
            width: w - 2 * pad,
            height: 1
        )
        CATransaction.commit()

        // --- Text Area (bottom 60%): 3-row hierarchy ---
        let textPadX = pad + 1

        // Font sizes with min/max limits (matching HTML design spec)
        let nameFontSize = clampedFontSize(base: 12, scale: scale, min: 8, max: 18)
        let modelFontSize = clampedFontSize(base: 8, scale: scale, min: 5, max: 13)
        let subtitleFontSize = clampedFontSize(base: 8, scale: scale, min: 6, max: 13)
        let messageFontSize = clampedFontSize(base: 7, scale: scale, min: 5, max: 12)

        // Update fonts
        nameLabel.font = NSFont.monospacedSystemFont(ofSize: nameFontSize, weight: .semibold)
        modelLabel.font = NSFont.monospacedSystemFont(ofSize: modelFontSize, weight: .regular)
        subtitleLabel.font = NSFont.monospacedSystemFont(ofSize: subtitleFontSize, weight: .medium)
        messageLabel.font = .systemFont(ofSize: messageFontSize)

        // Row heights
        let row1H = nameFontSize + 4          // Agent ID (larger, centered)
        let row2H = Swift.max(modelFontSize, subtitleFontSize) + 3  // Model + State
        let textW = w - 2 * textPadX

        // Differentiated gaps (matching HTML design spec):
        //   Separator → Row1 top padding: 4pt (breathing room below divider)
        //   Row1 → Row2: 4pt (wider, visual hierarchy separation)
        //   Row2 → Row3: 2pt (compact)
        //   Row3 bottom padding: 2pt
        let topPad = Swift.max(2, 4 * scale)      // Separator → Row1 gap
        let gap1to2 = Swift.max(2, 4 * scale)     // Title → Subtitle gap
        let gap2to3 = Swift.max(1, 2 * scale)     // Subtitle → Body gap
        let bottomPad: CGFloat = 2                 // Row3 bottom padding

        // Row 3 (message) gets all remaining space — multi-line
        let fixedRowsH = topPad + row1H + gap1to2 + row2H + gap2to3 + bottomPad
        let row3H = Swift.max(messageFontSize + 3, textAreaH - fixedRowsH)

        // In NSView coords (y=0 at bottom), lay out bottom-up:
        // Row3 (message) at bottom, Row2 (model+state) in middle, Row1 (name) on top
        // topPad reserves space between separator line and Row1
        let row3Y = bottomPad
        let row2Y = row3Y + row3H + gap2to3
        let row1Y = row2Y + row2H + gap1to2

        // Row 1: Agent ID — full width
        nameLabel.frame = NSRect(x: textPadX, y: row1Y, width: textW, height: row1H)

        // Row 2: Model (left 50%) + ● State (right 50%)
        let halfW = textW * 0.5
        modelLabel.frame = NSRect(x: textPadX, y: row2Y, width: halfW, height: row2H)
        subtitleLabel.frame = NSRect(x: textPadX + halfW, y: row2Y, width: halfW, height: row2H)

        // Row 3: Message — full width, multi-line
        messageLabel.frame = NSRect(x: textPadX, y: row3Y, width: textW, height: row3H)

        // --- Edge Glow (bottom 4px) ---
        let edgeGlowH: CGFloat = Swift.max(2, 4 * scale)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edgeGlowLayer.frame = CGRect(x: 0, y: 0, width: w, height: edgeGlowH)
        CATransaction.commit()
    }
}

// MARK: - Empty Room Cell

/// An empty cell in the pure grid — dark slot with a faded "+" icon.
class EmptyRoomCell: NSView {
    private let roomBgLayer = CALayer()    // Theme room background image
    private let windowLayer = CALayer()
    private let plusLayer = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 6

        // Room background image layer
        roomBgLayer.contentsGravity = .resize
        roomBgLayer.masksToBounds = true
        roomBgLayer.cornerRadius = 6
        layer?.addSublayer(roomBgLayer)

        // Dark window background (subtle, almost invisible)
        windowLayer.backgroundColor = NSColor.white.withAlphaComponent(0.01).cgColor
        windowLayer.cornerRadius = 6
        windowLayer.borderWidth = 1
        windowLayer.borderColor = NSColor.white.withAlphaComponent(0.04).cgColor
        layer?.addSublayer(windowLayer)

        // Faint "+" icon
        plusLayer.fillColor = nil
        plusLayer.strokeColor = NSColor.white.withAlphaComponent(0.06).cgColor
        plusLayer.lineWidth = 1.0
        plusLayer.lineCap = .round
        layer?.addSublayer(plusLayer)

        applyRoomBackground()

        NotificationCenter.default.addObserver(
            self, selector: #selector(themeDidChange),
            name: ThemeManager.themeDidChangeNotification, object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    @objc private func themeDidChange() {
        applyRoomBackground()
        needsLayout = true
    }

    private func applyRoomBackground() {
        let tm = ThemeManager.shared
        if let bgImg = tm.currentRoomBackgroundImage {
            roomBgLayer.contents = bgImg
            roomBgLayer.contentsGravity = tm.roomBackgroundGravity
            roomBgLayer.isHidden = false
            windowLayer.isHidden = true
        } else {
            roomBgLayer.contents = nil
            roomBgLayer.isHidden = true
            windowLayer.isHidden = false
        }
    }

    override func layout() {
        super.layout()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        roomBgLayer.frame = bounds
        windowLayer.frame = bounds
        CATransaction.commit()

        // Draw "+" in center
        let plusSize: CGFloat = min(bounds.width, bounds.height) * 0.15
        let cx = bounds.midX
        let cy = bounds.midY
        let path = CGMutablePath()
        path.move(to: CGPoint(x: cx - plusSize / 2, y: cy))
        path.addLine(to: CGPoint(x: cx + plusSize / 2, y: cy))
        path.move(to: CGPoint(x: cx, y: cy - plusSize / 2))
        path.addLine(to: CGPoint(x: cx, y: cy + plusSize / 2))
        plusLayer.path = path
    }
}
