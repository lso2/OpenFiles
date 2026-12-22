// ExplorerHeaderView.swift
// Header row of the details list with Explorer's flat background past the last column.
// Exists to draw the header row with no AppKit material behind or past the column cells, and with a select-all check box.
// Defines: ExplorerHeaderView
// Notes: docs/notes/app/Sources/OpenFiles/FileList/ExplorerHeaderView.swift.md
import AppKit

final class ExplorerHeaderView: NSTableHeaderView {
    /// Called for a click on a header cell's check box; other clicks sort as usual.
    var onCheckBoxClick: (() -> Void)?

    override func draw(_ dirtyRect: NSRect) {
        Theme.fileListBackground.setFill()
        bounds.fill()
        super.draw(dirtyRect)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let index = column(at: point)
        if index >= 0, let tableView, index < tableView.tableColumns.count,
           let cell = tableView.tableColumns[index].headerCell as? ExplorerHeaderCell, cell.checkBoxState != nil,
           cell.checkBoxRect(in: headerRect(ofColumn: index), flipped: isFlipped).contains(point) {
            onCheckBoxClick?()
            return
        }
        super.mouseDown(with: event)
    }
}
