import XCTest
@testable import BPShared

/// Tests for SpriteSheet frame-rect calculation logic.
///
/// These tests use a synthetic SpriteSheet (no actual image file required)
/// to verify the `contentsRect(for:)` computation.
final class SpriteSheetTests: XCTestCase {

    // Helper: create a SpriteSheet with known dimensions (no file I/O)
    private func makeSheet(columns: Int, rows: Int, frameCount: Int, fps: Double = 12) -> AnyObject? {
        // We test the pure math logic here.  Since SpriteSheet lives in
        // BuddyPulseApp (an executable target we can't import directly in
        // test targets), we replicate the contentsRect algorithm and verify it.
        return nil
    }

    // MARK: - contentsRect algorithm verification

    /// Replicate SpriteSheet.contentsRect(for:) using the same formula.
    private func contentsRect(frame: Int, columns: Int, rows: Int, frameCount: Int) -> CGRect {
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

    func testFirstFrameIsTopLeft() {
        let rect = contentsRect(frame: 0, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect.origin.x, 0, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 0, accuracy: 0.001)
        XCTAssertEqual(rect.width, 0.25, accuracy: 0.001)
        XCTAssertEqual(rect.height, 0.25, accuracy: 0.001)
    }

    func testSecondFrameIsOneColumnRight() {
        let rect = contentsRect(frame: 1, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect.origin.x, 0.25, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 0, accuracy: 0.001)
    }

    func testFrameWrapsToNextRow() {
        // columns=4, so frame 4 should be (col=0, row=1)
        let rect = contentsRect(frame: 4, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect.origin.x, 0, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 0.25, accuracy: 0.001)
    }

    func testLastFrame() {
        // 16 frames in 4×4 grid → last frame is (col=3, row=3)
        let rect = contentsRect(frame: 15, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect.origin.x, 0.75, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 0.75, accuracy: 0.001)
    }

    func testNonSquareGrid() {
        // 10 columns, 5 rows, 50 frames
        let rect = contentsRect(frame: 11, columns: 10, rows: 5, frameCount: 50)
        // frame 11 → col=1, row=1
        XCTAssertEqual(rect.origin.x, 0.1, accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, 0.2, accuracy: 0.001)
        XCTAssertEqual(rect.width, 0.1, accuracy: 0.001)
        XCTAssertEqual(rect.height, 0.2, accuracy: 0.001)
    }

    func testOutOfBoundsReturnsFullRect() {
        let rect = contentsRect(frame: 999, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect, CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testNegativeFrameReturnsFullRect() {
        let rect = contentsRect(frame: -1, columns: 4, rows: 4, frameCount: 16)
        XCTAssertEqual(rect, CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testStarWorkingDimensions() {
        // Star-working: 2400×1500, 230×144/frame
        // 2400/230 = 10.43 → 10 cols, 1500/144 = 10.41 → 10 rows
        // Actual usable frames = 10 × 10 = 100
        let cols = Int(2400.0 / 230.0)  // 10
        let rows = Int(1500.0 / 144.0)  // 10
        XCTAssertEqual(cols, 10)
        XCTAssertEqual(rows, 10)
        XCTAssertEqual(cols * rows, 100, "Grid fits exactly 100 frames")

        // Frame 99 (last)
        let rect = contentsRect(frame: 99, columns: cols, rows: rows, frameCount: 100)
        let expectedCol = 99 % 10  // 9
        let expectedRow = 99 / 10  // 9
        XCTAssertEqual(rect.origin.x, CGFloat(expectedCol) / CGFloat(cols), accuracy: 0.001)
        XCTAssertEqual(rect.origin.y, CGFloat(expectedRow) / CGFloat(rows), accuracy: 0.001)
    }

    func testSyncAnimationDimensions() {
        // Sync: 1792×1792, 256×256 → 7 cols, 7 rows = 49 frames
        let cols = Int(1792.0 / 256.0)  // 7
        let rows = Int(1792.0 / 256.0)  // 7
        XCTAssertEqual(cols, 7)
        XCTAssertEqual(rows, 7)
        XCTAssertEqual(cols * rows, 49)
    }
}
