import AppKit
import BPShared

/// Global sprite cache — loads each spritesheet once and caches it for reuse
/// across all `SpriteAnimator` instances.
///
/// Uses lazy loading: the sheet for a state is created on first request,
/// then stored in a dictionary.
final class SpriteCache {
    static let shared = SpriteCache()
    private init() {}

    private var cache: [AgentState: SpriteSheet] = [:]
    private var failedStates: Set<AgentState> = []  // avoid retrying broken assets

    /// Returns the cached `SpriteSheet` for the given state, or `nil` if
    /// no sprite asset is available (caller should fall back to GeometricAnimator).
    func spriteSheet(for state: AgentState) -> SpriteSheet? {
        if let cached = cache[state] {
            return cached
        }
        if failedStates.contains(state) {
            return nil
        }

        if let sheet = Self.createSheet(for: state) {
            cache[state] = sheet
            return sheet
        } else {
            failedStates.insert(state)
            return nil
        }
    }

    /// Preload all sprite sheets (call once at startup on a background queue).
    func preloadAll() {
        for state in AgentState.allCases {
            _ = spriteSheet(for: state)
        }
    }

    // MARK: - Asset Definitions

    /// Master mapping from AgentState → (filename, frameSize, frameCount, fps).
    ///
    /// File names refer to PNG spritesheets in `Resources/Sprites/`.
    /// These are pre-converted from the Star-Office-UI webp originals.
    private static func createSheet(for state: AgentState) -> SpriteSheet? {
        switch state {
        case .writing, .researching, .executing, .thinking, .waiting:
            // star-working: 2400×1500 → 230×144 per frame
            // 2400/230=10 cols, 1500/144=10 rows → 100 usable frames @ 12fps
            return SpriteSheet(
                named: "star-working-grid.png",
                frameSize: CGSize(width: 230, height: 144),
                frameCount: 100,
                fps: 12
            )

        case .idle:
            // star-idle: single static frame (extracted from working spritesheet frame 10)
            return SpriteSheet(
                named: "star-idle.png",
                frameSize: CGSize(width: 230, height: 144),
                frameCount: 1,
                fps: 1
            )

        case .syncing:
            // sync-animation: 1792×1792 → 256×256 per frame, ~49 frames @ 12fps
            return SpriteSheet(
                named: "sync-animation-grid.png",
                frameSize: CGSize(width: 256, height: 256),
                frameCount: 49,
                fps: 12
            )

        case .error:
            // error-bug: 1760×1980 → 180×180 per frame
            // 1760/180=9 cols, 1980/180=11 rows → 99 usable frames @ 12fps
            return SpriteSheet(
                named: "error-bug-grid.png",
                frameSize: CGSize(width: 180, height: 180),
                frameCount: 99,
                fps: 12
            )

        case .offline:
            // No animation for offline — returns nil → fallback handles it
            return nil
        }
    }
}
