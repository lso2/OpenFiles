// RibbonColumnsView.swift
// Lays out one group's buttons in columns: a large button alone, or up to 3 small buttons stacked from the top.
// Exists to lay out a group's columns with Explorer's spacing, in the ribbon and in the panel of a folded group.
// Defines: RibbonColumnsView
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonColumnsView.swift.md
import AppKit

final class RibbonColumnsView: NSView {
    enum Column {
        case large(RibbonButton)
        /// At most 3 small buttons or check boxes.
        case small([RibbonButton])
        /// A line between two columns, as between Copy to and Delete.
        case separator
    }

    /// The columns' height; the group label goes below it.
    static let height: CGFloat = 74
    private static let sidePadding: CGFloat = 4
    private static let columnGap: CGFloat = 2
    private static let separatorWidth: CGFloat = 9
    private static let largeTop: CGFloat = 2
    // Small rows centered 15.5, 36.5, and 57.5 points from the top, as measured in Explorer.
    private static let smallRowTops: [CGFloat] = [5, 26, 47]

    private let columns: [Column]
    private var separatorPositions: [CGFloat] = []

    init(_ columns: [Column]) {
        self.columns = columns
        super.init(frame: .zero)
        for button in Self.buttons(in: columns) {
            addSubview(button)
        }
        layoutColumns()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    var buttons: [RibbonButton] {
        Self.buttons(in: columns)
    }

    private static func buttons(in columns: [Column]) -> [RibbonButton] {
        columns.flatMap { column -> [RibbonButton] in
            switch column {
            case .large(let button): return [button]
            case .small(let buttons): return Array(buttons.prefix(3))
            case .separator: return []
            }
        }
    }

    /// Places every button at its own size and sets this view's width to fit; run again after a button resizes.
    func layoutColumns() {
        var x = Self.sidePadding
        separatorPositions = []
        for (index, column) in columns.enumerated() {
            if index > 0 { x += Self.columnGap }
            switch column {
            case .large(let button):
                button.setFrameOrigin(NSPoint(x: x, y: Self.largeTop))
                x += button.frame.width
            case .small(let buttons):
                let stack = Array(buttons.prefix(3))
                for (row, button) in stack.enumerated() {
                    button.setFrameOrigin(NSPoint(x: x, y: Self.smallRowTops[row]))
                }
                x += stack.map(\.frame.width).max() ?? 0
            case .separator:
                separatorPositions.append(x + floor(Self.separatorWidth / 2))
                x += Self.separatorWidth
            }
        }
        setFrameSize(NSSize(width: x + Self.sidePadding, height: Self.height))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.ribbonGroupSeparator.setFill()
        for x in separatorPositions {
            NSRect(x: x, y: 6, width: 1, height: 62).fill()
        }
    }
}
