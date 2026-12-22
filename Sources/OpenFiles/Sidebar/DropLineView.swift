// DropLineView.swift
// A 2-point accent line drawn over part of the pane where a dragged pin, tab, or group would land.
// Exists to reproduce QuickPane's DropLineAdorner: a 2-point line in the accent color, inset 6 points at each end.
// Defines: DropLineView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/DropLineView.swift.md
import AppKit

final class DropLineView: NSView {
    private var line: NSRect? {
        didSet { needsDisplay = true }
    }

    /// Adds a line view on top of `host`, covering it.
    static func attach(to host: NSView) -> DropLineView {
        let view = DropLineView()
        view.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: host.topAnchor),
            view.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
        return view
    }

    /// A horizontal line centered on `y`, in this view's coordinates.
    func showHorizontal(at y: CGFloat) {
        line = NSRect(x: 6, y: y - 1, width: max(0, bounds.width - 12), height: 2)
    }

    /// A vertical line centered on `x`, in this view's coordinates.
    func showVertical(at x: CGFloat) {
        line = NSRect(x: x - 1, y: 2, width: 2, height: max(0, bounds.height - 4))
    }

    func hide() {
        line = nil
    }

    // Clicks and drops pass through to the views under the line.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let line else { return }
        Theme.accent.setFill()
        NSBezierPath(roundedRect: line, xRadius: 1, yRadius: 1).fill()
    }
}
