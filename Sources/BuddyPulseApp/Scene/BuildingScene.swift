import AppKit
import BPShared
import BPAppCore
import Combine

/// Pure grid scene — fills the entire window with Agent cells.
/// Replaces the previous building scene (sky / roof / ground removed).
/// Each cell slot maps to an Agent (RoomCell) or an empty window (EmptyRoomCell).
class BuildingScene: NSView {
    private let registry: AgentRegistry
    private var cancellables = Set<AnyCancellable>()
    private var roomCells: [NSView] = []

    // Design constants
    private enum Design {
        // Grid padding & gap
        static let edgePadding: CGFloat = 4      // Global edge padding (all sides)
        static let cellGap: CGFloat = 4           // Gap between cells

        // Maximum cell size — cells never grow beyond this
        static let maxCellWidth: CGFloat = 320
        static let maxCellHeight: CGFloat = 280

        // Minimum grid: 1×1 (single agent fills the window)
        static let minColumns = 1
        static let minRows = 1
    }

    /// Current dynamic grid dimensions, recalculated on layout.
    private var currentColumns: Int = 3
    private var currentRows: Int = 3

    // Background layers
    private let bgGradientLayer = CAGradientLayer()    // L0: deep dark gradient
    private let dotPatternLayer = CALayer()             // L1: micro dot pattern
    private let backgroundImageLayer = CALayer()        // L2: theme background image

    init(registry: AgentRegistry) {
        self.registry = registry
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        setupLayers()
        applyTheme()

        // Observe registry changes
        registry.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildRooms()
            }
            .store(in: &cancellables)

        // Observe theme changes
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeDidChange),
            name: ThemeManager.themeDidChangeNotification, object: nil
        )

        rebuildRooms()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func themeDidChange() {
        applyTheme()
        needsLayout = true
    }

    /// Apply the current theme's background image and colors.
    private func applyTheme() {
        let tm = ThemeManager.shared

        // Background image
        if let bgImage = tm.currentBackgroundImage {
            backgroundImageLayer.contents = bgImage
            backgroundImageLayer.contentsGravity = .resizeAspectFill
            backgroundImageLayer.isHidden = false
            // When using a background image, hide the default gradient + dot pattern
            bgGradientLayer.isHidden = true
            dotPatternLayer.isHidden = true
        } else {
            backgroundImageLayer.contents = nil
            backgroundImageLayer.isHidden = true
            bgGradientLayer.isHidden = false
            dotPatternLayer.isHidden = false
        }
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    // MARK: - Setup

    private func setupLayers() {
        guard let rootLayer = layer else { return }

        // L0: Background gradient (deep dark blue-gray)
        bgGradientLayer.colors = [
            NSColor(red: 0.05, green: 0.05, blue: 0.07, alpha: 1.0).cgColor,  // #0D0D12
            NSColor(red: 0.10, green: 0.10, blue: 0.14, alpha: 1.0).cgColor,  // #1A1A24
        ]
        bgGradientLayer.startPoint = CGPoint(x: 0.5, y: 1.0)
        bgGradientLayer.endPoint = CGPoint(x: 0.5, y: 0.0)
        rootLayer.addSublayer(bgGradientLayer)

        // L1: Micro dot pattern (very subtle 20×20 grid)
        // Rendered as a tiled image pattern
        dotPatternLayer.backgroundColor = NSColor.clear.cgColor
        rootLayer.addSublayer(dotPatternLayer)

        // L2: Theme background image (covers everything when active)
        backgroundImageLayer.contentsGravity = .resizeAspectFill
        backgroundImageLayer.isHidden = true
        rootLayer.addSublayer(backgroundImageLayer)
    }

    // MARK: - Room Management

    private func rebuildRooms() {
        roomCells.forEach { $0.removeFromSuperview() }
        roomCells.removeAll()

        let agents = registry.allAgents
        let totalSlots = currentColumns * currentRows

        for i in 0..<totalSlots {
            if i < agents.count {
                let cell = RoomCell(agentInfo: agents[i])
                addSubview(cell)
                roomCells.append(cell)
            } else {
                let empty = EmptyRoomCell()
                addSubview(empty)
                roomCells.append(empty)
            }
        }

        layoutAllElements()
    }

    // MARK: - Layout

    override func layout() {
        super.layout()
        recalculateGridIfNeeded()
        layoutAllElements()
    }

    /// Recalculate dynamic columns/rows based on current view size.
    /// If the grid dimensions changed, triggers a full room rebuild.
    private func recalculateGridIfNeeded() {
        let w = bounds.width
        let h = bounds.height
        guard w > 0, h > 0 else { return }

        let pad = Design.edgePadding
        let gap = Design.cellGap

        let innerW = w - 2 * pad
        let innerH = h - 2 * pad

        // Calculate how many columns/rows fit without exceeding maxCellSize
        let cols = max(Design.minColumns, Int(floor((innerW + gap) / (Design.maxCellWidth + gap))))
        let rows = max(Design.minRows, Int(floor((innerH + gap) / (Design.maxCellHeight + gap))))

        if cols != currentColumns || rows != currentRows {
            currentColumns = cols
            currentRows = rows
            rebuildRooms()  // triggers layoutAllElements internally
        }
    }

    private func layoutAllElements() {
        let w = bounds.width
        let h = bounds.height
        guard w > 0, h > 0 else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        // Background layers fill entire view
        bgGradientLayer.frame = CGRect(x: 0, y: 0, width: w, height: h)
        dotPatternLayer.frame = CGRect(x: 0, y: 0, width: w, height: h)
        backgroundImageLayer.frame = CGRect(x: 0, y: 0, width: w, height: h)

        // Layout cells in a pure grid
        layoutCells(w: w, h: h)

        CATransaction.commit()
    }

    private func layoutCells(w: CGFloat, h: CGFloat) {
        let pad = Design.edgePadding
        let gap = Design.cellGap

        let innerW = w - 2 * pad
        let innerH = h - 2 * pad

        let cellW = (innerW - gap * CGFloat(currentColumns - 1)) / CGFloat(currentColumns)
        let cellH = (innerH - gap * CGFloat(currentRows - 1)) / CGFloat(currentRows)

        for (i, cell) in roomCells.enumerated() {
            let col = i % currentColumns
            let row = i / currentColumns

            // In NSView coordinates, y increases upward.
            // Row 0 should be at the top (highest y).
            let flippedRow = (currentRows - 1) - row

            let x = pad + CGFloat(col) * (cellW + gap)
            let y = pad + CGFloat(flippedRow) * (cellH + gap)

            cell.frame = NSRect(x: x, y: y, width: cellW, height: cellH)
        }
    }
}
