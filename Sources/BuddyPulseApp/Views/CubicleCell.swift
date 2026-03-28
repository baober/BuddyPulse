import AppKit
import BPShared
import BPAppCore
import Combine

class CubicleCell: NSView {
    private let agentInfo: AgentInfo
    private var cancellables = Set<AnyCancellable>()

    // Sub-views
    private let animationView: SpriteAnimator
    private let statusIndicator = StatusIndicator()
    private let nameLabel = NSTextField(labelWithString: "")
    private let stateLabel = NSTextField(labelWithString: "")
    private let messageLabel = NSTextField(labelWithString: "")

    // Layers for background effects
    private let gradientLayer = CAGradientLayer()

    init(agentInfo: AgentInfo) {
        self.agentInfo = agentInfo
        self.animationView = SpriteAnimator()

        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.masksToBounds = true

        // Background gradient
        gradientLayer.cornerRadius = 8
        gradientLayer.colors = [
            NSColor.controlBackgroundColor.cgColor,
            NSColor.controlBackgroundColor.withAlphaComponent(0.9).cgColor,
        ]
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        layer?.insertSublayer(gradientLayer, at: 0)

        setupLabels()
        addSubview(animationView)
        addSubview(statusIndicator)
        addSubview(nameLabel)
        addSubview(stateLabel)
        addSubview(messageLabel)

        // Observe state changes
        agentInfo.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateUI(state: state)
            }
            .store(in: &cancellables)

        // Observe message changes
        agentInfo.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] msg in
                self?.messageLabel.stringValue = msg ?? ""
            }
            .store(in: &cancellables)

        updateUI(state: agentInfo.state)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    // MARK: - Setup

    private func setupLabels() {
        // Agent name — use monospace for pixel vibe
        nameLabel.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
        nameLabel.textColor = .labelColor
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.alignment = .center

        // State badge
        stateLabel.font = NSFont.monospacedSystemFont(ofSize: 9, weight: .medium)
        stateLabel.lineBreakMode = .byClipping
        stateLabel.alignment = .center

        // Message
        messageLabel.font = .systemFont(ofSize: 9)
        messageLabel.textColor = .secondaryLabelColor
        messageLabel.lineBreakMode = .byTruncatingTail
        messageLabel.alignment = .center
    }

    // MARK: - State Updates

    private func updateUI(state: AgentState) {
        nameLabel.stringValue = agentInfo.displayName
        stateLabel.stringValue = "[\(state.displayName)]"
        stateLabel.textColor = stateColor(for: state)

        // Animate sprite
        animationView.animate(state: state)

        // Update status indicator
        statusIndicator.update(state: state)

        // Update border color to match state
        let color = stateColor(for: state)
        layer?.borderColor = color.withAlphaComponent(0.4).cgColor

        // Update background gradient tint
        updateGradientTint(for: state)
    }

    private func updateGradientTint(for state: AgentState) {
        let tint = stateColor(for: state).withAlphaComponent(0.06)
        let base = NSColor.controlBackgroundColor

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.3)
        gradientLayer.colors = [
            base.cgColor,
            tint.cgColor,
        ]
        CATransaction.commit()
    }

    private func stateColor(for state: AgentState) -> NSColor {
        switch state {
        case .idle:        return .systemGray
        case .writing:     return .systemGreen
        case .researching: return .systemBlue
        case .executing:   return .systemOrange
        case .syncing:     return .systemPurple
        case .thinking:    return .systemTeal
        case .waiting:     return .systemYellow
        case .error:       return .systemRed
        case .offline:     return .tertiaryLabelColor
        }
    }

    // MARK: - Layout

    override func layout() {
        super.layout()
        let pad: CGFloat = 8
        let indicatorSize: CGFloat = 12
        let labelH: CGFloat = 14
        let smallLabelH: CGFloat = 12

        // Background gradient fills entire bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = bounds
        CATransaction.commit()

        // Status indicator — top-left
        statusIndicator.frame = NSRect(
            x: pad - 2,
            y: bounds.height - pad - indicatorSize + 2,
            width: indicatorSize,
            height: indicatorSize
        )

        // Animation area — centered, takes up ~55% of height
        let animH = bounds.height * 0.55
        let animW = bounds.width - 2 * pad
        let animY = bounds.height - pad - animH
        animationView.frame = NSRect(x: pad, y: animY, width: animW, height: animH)

        // Name — below animation
        nameLabel.frame = NSRect(
            x: pad,
            y: animY - labelH - 2,
            width: bounds.width - 2 * pad,
            height: labelH
        )

        // State — below name
        stateLabel.frame = NSRect(
            x: pad,
            y: nameLabel.frame.minY - smallLabelH,
            width: bounds.width - 2 * pad,
            height: smallLabelH
        )

        // Message — bottom
        messageLabel.frame = NSRect(
            x: pad,
            y: max(stateLabel.frame.minY - smallLabelH, 2),
            width: bounds.width - 2 * pad,
            height: smallLabelH
        )
    }
}
