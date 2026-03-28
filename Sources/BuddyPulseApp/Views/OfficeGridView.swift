import AppKit
import BPShared
import BPAppCore
import Combine

class OfficeGridView: NSView {
    private let registry: AgentRegistry
    private var cancellables = Set<AnyCancellable>()
    private var cells: [NSView] = []

    static let columns = 3
    static let cellPadding: CGFloat = 10

    init(registry: AgentRegistry) {
        self.registry = registry
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        registry.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildGrid()
            }
            .store(in: &cancellables)

        rebuildGrid()
    }

    required init?(coder: NSCoder) { fatalError("Not implemented") }

    override func layout() {
        super.layout()
        layoutCells()
    }

    private func rebuildGrid() {
        cells.forEach { $0.removeFromSuperview() }
        cells.removeAll()

        let agents = registry.allAgents
        let total = OfficeGridLayout.totalSlots(for: agents.count)

        for i in 0..<total {
            if i < agents.count {
                let cell = CubicleCell(agentInfo: agents[i])
                addSubview(cell)
                cells.append(cell)
            } else {
                let empty = EmptyCubicleCell()
                addSubview(empty)
                cells.append(empty)
            }
        }

        layoutCells()
    }

    private func layoutCells() {
        guard !cells.isEmpty else { return }

        let agents = registry.allAgents
        let columns = Self.columns
        let padding = Self.cellPadding

        if agents.count == 1 {
            let size = min(bounds.width * 0.7, bounds.height * 0.7)
            let x = (bounds.width - size) / 2
            let y = (bounds.height - size) / 2
            cells[0].frame = NSRect(x: x, y: y, width: size, height: size)
            return
        }

        let rows = OfficeGridLayout.rows(for: agents.count)
        let cellW = (bounds.width - padding * CGFloat(columns + 1)) / CGFloat(columns)
        let cellH = (bounds.height - padding * CGFloat(rows + 1)) / CGFloat(rows)

        for (i, cell) in cells.enumerated() {
            let col = i % columns
            let row = i / columns
            let x = padding + CGFloat(col) * (cellW + padding)
            let y = bounds.height - padding - CGFloat(row + 1) * (cellH + padding)
            cell.frame = NSRect(x: x, y: y, width: cellW, height: cellH)
        }
    }
}
