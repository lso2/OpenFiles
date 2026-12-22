// ExplorerHeaderCell.swift
// Column header cell drawn like Explorer's: flat background, right divider, sort arrow at the top center.
// Exists to draw the column header cell, sort arrow included, in Explorer's design.
// Defines: ExplorerHeaderCell
// Notes: docs/notes/app/Sources/OpenFiles/FileList/ExplorerHeaderCell.swift.md
import AppKit

final class ExplorerHeaderCell: NSTableHeaderCell {
    enum SortIndicator {
        case none, ascending, descending
    }

    var indicator: SortIndicator = .none
    var leadingInset: CGFloat = 7
    /// The select-all check box left of the title, shown while item check boxes are on; nil hides it.
    var checkBoxState: NSControl.StateValue?

    /// The check box's rectangle, centered on the title line within the leading inset.
    func checkBoxRect(in cellFrame: NSRect, flipped: Bool) -> NSRect {
        NSRect(x: cellFrame.minX + 1, y: y(fromTop: 12, height: 16, in: cellFrame, flipped: flipped), width: 16, height: 16)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
        Theme.fileListBackground.setFill()
        cellFrame.fill()
        Theme.headerDivider.setFill()
        NSRect(x: cellFrame.maxX - 1, y: cellFrame.minY, width: 1, height: cellFrame.height).fill()
        drawInterior(withFrame: cellFrame, in: controlView)
    }

    override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {
        let title = NSAttributedString(string: stringValue, attributes: [
            .font: NSFont.systemFont(ofSize: Metrics.headerFontSize),
            .foregroundColor: Theme.textPrimary,
        ])
        let height = title.size().height
        // The title center is 20 points below the top edge, with the sort arrow above it.
        let rect = NSRect(x: cellFrame.minX + leadingInset,
                          y: y(fromTop: 20 - height / 2, height: height, in: cellFrame, flipped: controlView.isFlipped),
                          width: max(0, cellFrame.width - leadingInset - 6), height: height)
        title.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        // NSTableHeaderView also draws the space before the first column and after the last with the last
        // column's cell and an empty title; those fillers get no arrow or check box.
        guard !stringValue.isEmpty else { return }
        drawIndicator(in: cellFrame, flipped: controlView.isFlipped)
        if let checkBoxState {
            let box = NSButtonCell()
            box.setButtonType(.switch)
            box.title = ""
            box.state = checkBoxState
            box.draw(withFrame: checkBoxRect(in: cellFrame, flipped: controlView.isFlipped), in: controlView)
        }
    }

    private func drawIndicator(in frame: NSRect, flipped: Bool) {
        guard indicator != .none else { return }
        let width: CGFloat = 7
        let height: CGFloat = 4
        let left = frame.midX - width / 2
        let top = y(fromTop: 7, height: height, in: frame, flipped: flipped)
        // `top` is the arrow rectangle's minY. Ascending points up on screen, which is minY only when flipped.
        let apexAtMinY = (indicator == .ascending) == flipped
        let apexY = apexAtMinY ? top : top + height
        let baseY = apexAtMinY ? top + height : top
        let path = NSBezierPath()
        path.move(to: NSPoint(x: left, y: baseY))
        path.line(to: NSPoint(x: left + width / 2, y: apexY))
        path.line(to: NSPoint(x: left + width, y: baseY))
        path.lineWidth = 1
        Theme.sortArrow.setStroke()
        path.stroke()
    }

    /// minY of a rectangle `offset` points below the top edge of `frame`.
    private func y(fromTop offset: CGFloat, height: CGFloat, in frame: NSRect, flipped: Bool) -> CGFloat {
        flipped ? frame.minY + offset : frame.maxY - offset - height
    }
}
