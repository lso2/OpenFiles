// FileTableSelectionBox.swift
// Explorer's selection box in the details list: a drag that starts below the rows selects every row the box touches.
// Exists to give the list the spec's rubber-band selection, drawn as a fill with no border.
// Defines: FileTableView.trackSelectionBox(from:event:), SelectionBoxView
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileTableSelectionBox.swift.md
import AppKit

extension FileTableView {
    /// Tracks the drag until the mouse-up. Without Command or Shift the box replaces the selection;
    /// with Shift it adds to the selection, and with Command it toggles the rows it touches.
    func trackSelectionBox(from start: NSPoint, event: NSEvent) {
        window?.makeFirstResponder(self)
        let toggles = event.modifierFlags.contains(.command)
        let keeps = toggles || event.modifierFlags.contains(.shift)
        let base = keeps ? selectedRowIndexes : IndexSet()
        if !keeps { deselectAll(nil) }
        let box = SelectionBoxView()
        addSubview(box)
        defer { box.removeFromSuperview() }
        while let next = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type == .leftMouseDragged {
            autoscroll(with: next)
            let point = convert(next.locationInWindow, from: nil)
            let rect = NSRect(x: min(start.x, point.x), y: min(start.y, point.y),
                              width: abs(point.x - start.x), height: abs(point.y - start.y))
            box.frame = rect
            let range = rows(in: rect)
            let touched = IndexSet(integersIn: range.location ..< range.location + range.length)
            selectRowIndexes(toggles ? base.symmetricDifference(touched) : base.union(touched), byExtendingSelection: false)
        }
    }
}

/// The box drawn during the drag: the accent fill at 20%, QuickPane's ItemActiveBackground, with no border.
final class SelectionBoxView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.activeFill.setFill()
        bounds.fill()
    }
}
