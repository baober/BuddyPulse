import AppKit
import BPShared

/// MVP animator: a circle with state-dependent Core Animation behaviors.
class GeometricAnimator: NSView, AgentAnimatable {
    private let circleLayer = CAShapeLayer()
    private var currentState: AgentState = .idle

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(circleLayer)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    override func layout() {
        super.layout()
        updateCirclePath()
    }

    private func updateCirclePath() {
        let size = min(bounds.width, bounds.height) * 0.6
        let origin = CGPoint(x: (bounds.width - size) / 2, y: (bounds.height - size) / 2)
        circleLayer.path = CGPath(ellipseIn: CGRect(origin: origin, size: CGSize(width: size, height: size)),
                                  transform: nil)
    }

    func animate(state: AgentState) {
        stopAnimation()
        currentState = state
        circleLayer.fillColor = fillColor(for: state).cgColor

        switch state {
        case .idle:
            addBreathingAnimation()
        case .writing:
            addPulseAnimation(speed: 1.0)
        case .researching:
            addRotationAnimation()
        case .executing:
            addBounceAnimation()
        case .syncing:
            addPulseAnimation(speed: 2.0)
        case .thinking:
            addPendulumAnimation()
        case .waiting:
            addPulseAnimation(speed: 0.4)
        case .error:
            addShakeAnimation()
        case .offline:
            circleLayer.opacity = 0.3
        }
    }

    func stopAnimation() {
        circleLayer.removeAllAnimations()
        circleLayer.opacity = 1.0
    }

    // MARK: - Colors

    private func fillColor(for state: AgentState) -> NSColor {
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

    private func addBreathingAnimation() {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 0.5
        anim.toValue = 1.0
        anim.duration = 2.0
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        circleLayer.add(anim, forKey: "breathing")
    }

    private func addPulseAnimation(speed: Double) {
        let anim = CABasicAnimation(keyPath: "transform.scale")
        anim.fromValue = 0.9
        anim.toValue = 1.1
        anim.duration = 0.6 / speed
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        circleLayer.add(anim, forKey: "pulse")
    }

    private func addRotationAnimation() {
        let anim = CABasicAnimation(keyPath: "transform.rotation.z")
        anim.fromValue = 0
        anim.toValue = 2.0 * Double.pi
        anim.duration = 3.0
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .linear)
        circleLayer.add(anim, forKey: "rotation")
    }

    private func addBounceAnimation() {
        let anim = CAKeyframeAnimation(keyPath: "position.y")
        let base = circleLayer.position.y
        anim.values = [base, base + 8, base, base - 4, base]
        anim.keyTimes = [0, 0.3, 0.5, 0.7, 1.0]
        anim.duration = 0.8
        anim.repeatCount = .infinity
        circleLayer.add(anim, forKey: "bounce")
    }

    private func addShakeAnimation() {
        let anim = CAKeyframeAnimation(keyPath: "position.x")
        let base = circleLayer.position.x
        anim.values = [base, base - 5, base + 5, base - 3, base + 3, base]
        anim.keyTimes = [0, 0.2, 0.4, 0.6, 0.8, 1.0]
        anim.duration = 0.5
        anim.repeatCount = .infinity
        circleLayer.add(anim, forKey: "shake")
    }

    private func addPendulumAnimation() {
        let anim = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        anim.values = [0, Double.pi * 0.15, 0, -Double.pi * 0.15, 0]
        anim.keyTimes = [0, 0.25, 0.5, 0.75, 1.0]
        anim.duration = 2.0
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        circleLayer.add(anim, forKey: "pendulum")
    }
}
