import AppKit

/// An empty cubicle cell — shown when there are fewer agents than grid slots.
/// Features a dashed border and a faded "+" icon to indicate available space.
class EmptyCubicleCell: NSView {
    private let borderLayer = CAShapeLayer()
    private let plusLayer = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.5).cgColor
        layer?.cornerRadius = 8

        // Dashed border
        borderLayer.fillColor = nil
        borderLayer.strokeColor = NSColor.separatorColor.withAlphaComponent(0.25).cgColor
        borderLayer.lineWidth = 1
        borderLayer.lineDashPattern = [6, 4]
        layer?.addSublayer(borderLayer)

        // Plus icon
        plusLayer.fillColor = nil
        plusLayer.strokeColor = NSColor.tertiaryLabelColor.withAlphaComponent(0.3).cgColor
        plusLayer.lineWidth = 1.5
        plusLayer.lineCap = .round
        layer?.addSublayer(plusLayer)
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    override func layout() {
        super.layout()
        let inset: CGFloat = 0.5
        borderLayer.path = CGPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset),
            cornerWidth: 8, cornerHeight: 8, transform: nil
        )

        // Draw a small "+" in the center
        let plusSize: CGFloat = 14
        let cx = bounds.midX
        let cy = bounds.midY
        let path = CGMutablePath()
        // Horizontal line
        path.move(to: CGPoint(x: cx - plusSize / 2, y: cy))
        path.addLine(to: CGPoint(x: cx + plusSize / 2, y: cy))
        // Vertical line
        path.move(to: CGPoint(x: cx, y: cy - plusSize / 2))
        path.addLine(to: CGPoint(x: cx, y: cy + plusSize / 2))
        plusLayer.path = path
    }
}
