import AppKit

/// Metadata + image for a grid-based spritesheet.
///
/// The spritesheet is a single image containing all frames arranged in a grid
/// (row-major, left-to-right, top-to-bottom). `SpriteAnimator` uses `columns`
/// and `rows` to compute `CALayer.contentsRect` for each frame.
struct SpriteSheet {
    let image: NSImage
    let frameSize: CGSize
    let frameCount: Int
    let columns: Int
    let rows: Int
    let framesPerSecond: Double

    /// Create a SpriteSheet from an image in the app bundle.
    ///
    /// - Parameters:
    ///   - named: Image file name (without path) looked up via `Bundle.main`.
    ///   - frameSize: Size of a single frame in **points** (not pixels).
    ///   - frameCount: Total number of usable frames in the sheet.
    ///   - fps: Playback speed (default 12).
    init?(named: String, frameSize: CGSize, frameCount: Int, fps: Double = 12.0) {
        // Try Bundle.main resource lookup, then fall back to direct path
        guard let img = NSImage(named: named)
                ?? Self.loadFromResources(named: named) else {
            return nil
        }
        self.image = img
        self.frameSize = frameSize
        self.frameCount = frameCount
        self.framesPerSecond = fps

        // Compute grid dimensions from the image's pixel size
        guard let rep = img.representations.first else { return nil }
        let pixelW = CGFloat(rep.pixelsWide)
        let pixelH = CGFloat(rep.pixelsHigh)

        guard frameSize.width > 0, frameSize.height > 0 else { return nil }
        self.columns = Int(pixelW / frameSize.width)
        self.rows = Int(pixelH / frameSize.height)

        guard columns > 0, rows > 0, columns * rows >= frameCount else { return nil }
    }

    /// Internal initializer for unit tests (no file I/O).
    init(image: NSImage, frameSize: CGSize, frameCount: Int, columns: Int, rows: Int, fps: Double = 12.0) {
        self.image = image
        self.frameSize = frameSize
        self.frameCount = frameCount
        self.columns = columns
        self.rows = rows
        self.framesPerSecond = fps
    }

    // MARK: - Frame Rect Calculation

    /// Returns the **normalized** `contentsRect` (0…1) for the given frame index.
    func contentsRect(for frame: Int) -> CGRect {
        guard columns > 0, rows > 0, frame >= 0, frame < frameCount else {
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let col = frame % columns
        let row = frame / columns
        return CGRect(
            x: CGFloat(col) / CGFloat(columns),
            y: CGFloat(row) / CGFloat(rows),
            width: 1.0 / CGFloat(columns),
            height: 1.0 / CGFloat(rows)
        )
    }

    // MARK: - Resource Loading

    private static func loadFromResources(named: String) -> NSImage? {
        let nameOnly = (named as NSString).deletingPathExtension
        let ext = (named as NSString).pathExtension

        // 1. Use SPM-generated Bundle.module (works for both library and executable targets)
        if let url = Bundle.module.url(forResource: nameOnly, withExtension: ext, subdirectory: "Sprites") {
            return NSImage(contentsOf: url)
        }
        // Also try flat (no subdirectory)
        if let url = Bundle.module.url(forResource: nameOnly, withExtension: ext) {
            return NSImage(contentsOf: url)
        }

        // 2. Fallback: look relative to the executable path
        guard let execPath = Bundle.main.executablePath else { return nil }
        let execDir = (execPath as NSString).deletingLastPathComponent

        let candidates = [
            (execDir as NSString).appendingPathComponent("Sprites/\(named)"),
            (execDir as NSString).appendingPathComponent("Resources/Sprites/\(named)"),
        ]
        for path in candidates {
            if FileManager.default.fileExists(atPath: path) {
                return NSImage(contentsOfFile: path)
            }
        }
        return nil
    }
}
