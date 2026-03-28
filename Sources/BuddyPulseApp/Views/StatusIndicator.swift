import AppKit
import BPShared

/// A small circular status indicator with a breathing/pulse animation.
///
/// Placed in the top-left corner of a `CubicleCell` to show the agent's
/// current state at a glance.
class StatusIndicator: NSView {
    private let dotLayer = CAShapeLayer()
    private let glowLayer = CAShapeLayer()
    private var currentState: AgentState = .offline

    static let diameter: CGFloat = 8

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        // Glow (behind the dot)
        glowLayer.opacity = 0.3
        layer?.addSublayer(glowLayer)

        // Solid dot
        layer?.addSublayer(dotLayer)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    override func layout() {
        super.layout()
        let d = Self.diameter
        let origin = CGPoint(
            x: (bounds.width - d) / 2,
            y: (bounds.height - d) / 2
        )
        let rect = CGRect(origin: origin, size: CGSize(width: d, height: d))
        let path = CGPath(ellipseIn: rect, transform: nil)
        dotLayer.path = path

        let glowRect = rect.insetBy(dx: -2, dy: -2)
        glowLayer.path = CGPath(ellipseIn: glowRect, transform: nil)
    }

    func update(state: AgentState) {
        dotLayer.removeAllAnimations()
        glowLayer.removeAllAnimations()
        currentState = state

        let color = stateColor(for: state)
        dotLayer.fillColor = color.cgColor
        glowLayer.fillColor = color.cgColor

        switch state {
        case .idle:
            addBreathingAnimation(to: glowLayer)
        case .writing, .researching, .executing:
            addPulseAnimation(to: dotLayer)
        case .syncing:
            addSpinAnimation(to: dotLayer)
        case .thinking:
            addSpinAnimation(to: dotLayer)
        case .waiting:
            addBreathingAnimation(to: dotLayer)
        case .error:
            addBlinkAnimation(to: dotLayer)
        case .offline:
            dotLayer.opacity = 0.3
            glowLayer.opacity = 0
        }
    }

    // MARK: - Colors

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

    // MARK: - Animations

    private func addBreathingAnimation(to layer: CALayer) {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 0.15
        anim.toValue = 0.5
        anim.duration = 2.0
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "breathing")
    }

    private func addPulseAnimation(to layer: CALayer) {
        let anim = CABasicAnimation(keyPath: "transform.scale")
        anim.fromValue = 0.85
        anim.toValue = 1.15
        anim.duration = 0.8
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "pulse")
    }

    private func addSpinAnimation(to layer: CALayer) {
        let anim = CABasicAnimation(keyPath: "transform.rotation.z")
        anim.fromValue = 0
        anim.toValue = 2.0 * Double.pi
        anim.duration = 2.0
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .linear)
        layer.add(anim, forKey: "spin")
    }

    private func addBlinkAnimation(to layer: CALayer) {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 1.0
        anim.toValue = 0.2
        anim.duration = 0.5
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "blink")
    }
}
