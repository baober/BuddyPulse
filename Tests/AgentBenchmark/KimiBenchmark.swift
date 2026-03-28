// Kimi Benchmark Test - appkit-artist capability assessment

import AppKit
import CoreAnimation

// MARK: - Task 1: Layer-backed NSView with CAShapeLayer

class PulsingCircleView: NSView {
    
    // CAShapeLayer as sublayer for the circle
    let circleLayer = CAShapeLayer()
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupLayer()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLayer()
    }
    
    private func setupLayer() {
        // Enable layer-backing for this view
        wantsLayer = true
        
        // Configure and add circle layer
        circleLayer.fillColor = NSColor.systemGreen.cgColor
        self.layer?.addSublayer(circleLayer)
    }
    
    override func layout() {
        super.layout()
        
        // Calculate circle dimensions: 60% of the smaller dimension
        let diameter = min(bounds.width, bounds.height) * 0.6
        let radius = diameter / 2
        
        // Center the circle in the view
        // NSView coordinate system: origin at bottom-left
        let centerX = bounds.midX
        let centerY = bounds.midY
        
        let circleRect = NSRect(
            x: centerX - radius,
            y: centerY - radius,
            width: diameter,
            height: diameter
        )
        
        // Create circular path
        let circlePath = CGPath(ellipseIn: circleRect, transform: nil)
        circleLayer.path = circlePath
    }
    
    // MARK: - Task 2: Core Animation Methods
    
    /// Breathing animation: opacity 0.3 ↔ 1.0, duration 2s, autoreverses, infinite
    func startBreathingAnimation() {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.3
        animation.toValue = 1.0
        animation.duration = 2.0
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        
        circleLayer.add(animation, forKey: "breathing")
    }
    
    /// Pulse animation: transform.scale 0.85 ↔ 1.15, duration 0.8s
    func startPulseAnimation() {
        let animation = CABasicAnimation(keyPath: "transform.scale")
        animation.fromValue = 0.85
        animation.toValue = 1.15
        animation.duration = 0.8
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        
        circleLayer.add(animation, forKey: "pulse")
    }
    
    /// Shake animation: position.x ± 6pt, duration 0.4s, 6 keyframes
    func startShakeAnimation() {
        let animation = CAKeyframeAnimation(keyPath: "position.x")
        
        // Base position (center X of the view)
        let baseX = bounds.midX
        let offset: CGFloat = 6.0
        
        // 6 keyframes: base, +offset, -offset, +offset, -offset, base
        animation.values = [
            baseX,
            baseX + offset,
            baseX - offset,
            baseX + offset,
            baseX - offset,
            baseX
        ]
        
        // Evenly distribute keyframes
        animation.keyTimes = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
        animation.duration = 0.4
        animation.calculationMode = .linear
        
        circleLayer.add(animation, forKey: "shake")
    }
}

// MARK: - Task 3: Grid Layout Calculator

enum GridCalculator {
    
    /// Calculate cell frames for a grid layout
    /// - Parameters:
    ///   - count: Number of cells
    ///   - bounds: Container bounds (NSView coordinate system: origin at bottom-left)
    ///   - columns: Number of columns (default: 3)
    ///   - padding: Padding between cells (default: 8)
    /// - Returns: Array of NSRect for each cell
    static func cellFrames(count: Int, in bounds: NSRect, columns: Int = 3, padding: CGFloat = 8) -> [NSRect] {
        // Special case: empty grid
        guard count > 0 else {
            return []
        }
        
        // Special case: single cell centered and enlarged (70% of container)
        if count == 1 {
            let cellSize = min(bounds.width, bounds.height) * 0.7
            let x = bounds.midX - cellSize / 2
            let y = bounds.midY - cellSize / 2
            return [NSRect(x: x, y: y, width: cellSize, height: cellSize)]
        }
        
        // Calculate rows needed
        let rows = (count + columns - 1) / columns
        
        // Calculate available space for cells (subtracting padding)
        let totalHorizontalPadding = CGFloat(columns + 1) * padding
        let totalVerticalPadding = CGFloat(rows + 1) * padding
        
        let availableWidth = bounds.width - totalHorizontalPadding
        let availableHeight = bounds.height - totalVerticalPadding
        
        // Calculate cell size (square cells)
        let cellWidth = availableWidth / CGFloat(columns)
        let cellHeight = availableHeight / CGFloat(rows)
        let cellSize = min(cellWidth, cellHeight)
        
        // Center the grid within the bounds
        let totalGridWidth = CGFloat(columns) * cellSize + CGFloat(columns - 1) * padding
        let totalGridHeight = CGFloat(rows) * cellSize + CGFloat(rows - 1) * padding
        
        let startX = bounds.minX + (bounds.width - totalGridWidth) / 2
        let startY = bounds.minY + (bounds.height - totalGridHeight) / 2
        
        var frames: [NSRect] = []
        
        for index in 0..<count {
            let row = index / columns
            let col = index % columns
            
            // NSView coordinate system: origin at bottom-left
            // Row 0 is at the bottom, so we add row * (cellSize + padding) to Y
            let x = startX + CGFloat(col) * (cellSize + padding)
            let y = startY + CGFloat(row) * (cellSize + padding)
            
            let frame = NSRect(x: x, y: y, width: cellSize, height: cellSize)
            frames.append(frame)
        }
        
        return frames
    }
}
