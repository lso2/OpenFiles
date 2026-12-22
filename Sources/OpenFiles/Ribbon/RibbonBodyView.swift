// RibbonBodyView.swift
// The ribbon's command area for the selected tab: its groups from left to right over the ribbon background.
// Exists to fold groups from the right into single buttons when the window is too narrow, as Explorer does.
// Defines: RibbonBodyView
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonBodyView.swift.md
import AppKit

final class RibbonBodyView: NSView {
    /// The selected tab's horizontal range in this view; the top line is left out there so the tab opens into the body.
    var openRange: ClosedRange<CGFloat>? {
        didSet { if oldValue != openRange { needsDisplay = true } }
    }
    private(set) var groups: [RibbonGroupView] = []

    override var isFlipped: Bool {
        true
    }

    func show(_ groups: [RibbonGroupView]) {
        for group in self.groups where !groups.contains(where: { $0 === group }) {
            group.closePanel()
            group.removeFromSuperview()
        }
        self.groups = groups
        for group in groups where group.superview !== self {
            addSubview(group)
        }
        needsLayout = true
    }

    func closePanels() {
        groups.forEach { $0.closePanel() }
    }

    override func layout() {
        super.layout()
        // Groups fold from the right, one at a time, until the rest fit.
        var firstFolded = groups.count
        while firstFolded > 0 && width(foldingFrom: firstFolded) > bounds.width {
            firstFolded -= 1
        }
        var x: CGFloat = 0
        for (index, group) in groups.enumerated() {
            group.setFolded(index >= firstFolded)
            let width = group.isFolded ? group.foldedWidth : group.unfoldedWidth
            group.frame = NSRect(x: x, y: 0, width: width, height: bounds.height)
            x += width
        }
    }

    private func width(foldingFrom index: Int) -> CGFloat {
        groups.enumerated().reduce(0) { sum, entry in
            sum + (entry.offset >= index ? entry.element.foldedWidth : entry.element.unfoldedWidth)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.ribbonBackground.setFill()
        bounds.fill()
        Theme.ribbonEdge.setFill()
        if let openRange {
            NSRect(x: 0, y: 0, width: max(0, openRange.lowerBound), height: 1).fill()
            NSRect(x: openRange.upperBound, y: 0, width: max(0, bounds.width - openRange.upperBound), height: 1).fill()
        } else {
            NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
        }
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
    }
}
