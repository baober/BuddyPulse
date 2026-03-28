import AppKit
import BPShared

/// Frame-by-frame animator driven by `CALayer.contentsRect`.
///
/// Conforms to `AgentAnimatable` so it can be a drop-in replacement for
/// `GeometricAnimator` inside `CubicleCell`.
///
/// ## How it works
/// 1. The full spritesheet image is set as `layer.contents`.
/// 2. A `Timer` advances `currentFrame` at the sheet's fps.
/// 3. Each tick updates `layer.contentsRect` to show only the current frame.
/// 4. On state change the spritesheet is swapped and the timer reset.
class SpriteAnimator: NSView, AgentAnimatable {

    // MARK: - Layers

    /// The layer that shows the current sprite frame.
    private let spriteLayer = CALayer()

    /// Fallback geometric circle when no spritesheet is available.
    private lazy var fallbackAnimator: GeometricAnimator = {
        let g = GeometricAnimator(frame: bounds)
        g.autoresizingMask = [.width, .height]
        return g
    }()
    private var usingFallback = false

    // MARK: - Animation State

    private var currentSheet: SpriteSheet?
    private var currentFrame: Int = 0
    private var frameTimer: Timer?
    private var currentState: AgentState = .offline

    // MARK: - Init

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true

        spriteLayer.contentsGravity = .resizeAspect
        spriteLayer.magnificationFilter = .nearest   // pixel-art crisp scaling
        spriteLayer.minificationFilter = .nearest
        layer?.addSublayer(spriteLayer)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    // MARK: - Layout

    override func layout() {
        super.layout()
        spriteLayer.frame = bounds
        if usingFallback {
            fallbackAnimator.frame = bounds
        }
    }

    // MARK: - AgentAnimatable

    func animate(state: AgentState) {
        stopAnimation()
        currentState = state

        if let sheet = SpriteCache.shared.spriteSheet(for: state) {
            // --- Sprite path ---
            removeFallback()
            currentSheet = sheet
            spriteLayer.isHidden = false
            spriteLayer.contents = sheet.image
            currentFrame = 0
            showFrame(0)

            if sheet.frameCount > 1 {
                startTimer(fps: sheet.framesPerSecond)
            }
        } else {
            // --- Fallback path ---
            switchToFallback(state: state)
        }
    }

    func stopAnimation() {
        frameTimer?.invalidate()
        frameTimer = nil
        currentSheet = nil
        currentFrame = 0
    }

    // MARK: - Frame Ticking

    private func startTimer(fps: Double) {
        let interval = 1.0 / max(fps, 1.0)
        frameTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.advanceFrame()
        }
        // Allow animation while tracking (e.g. during window resize)
        RunLoop.current.add(frameTimer!, forMode: .common)
    }

    private func advanceFrame() {
        guard let sheet = currentSheet else { return }
        currentFrame = (currentFrame + 1) % sheet.frameCount
        showFrame(currentFrame)
    }

    private func showFrame(_ index: Int) {
        guard let sheet = currentSheet else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spriteLayer.contentsRect = sheet.contentsRect(for: index)
        CATransaction.commit()
    }

    // MARK: - Fallback

    private func switchToFallback(state: AgentState) {
        spriteLayer.isHidden = true
        if !usingFallback {
            usingFallback = true
            fallbackAnimator.frame = bounds
            addSubview(fallbackAnimator)
        }
        fallbackAnimator.animate(state: state)
    }

    private func removeFallback() {
        if usingFallback {
            fallbackAnimator.stopAnimation()
            fallbackAnimator.removeFromSuperview()
            usingFallback = false
        }
    }

    deinit {
        frameTimer?.invalidate()
    }
}
