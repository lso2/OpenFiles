// FileListColumnFit.swift
// Explorer's Size all columns to fit: each column as wide as its widest text, header title included.
// Exists to measure, for the View tab's command, the same text the cells show.
// Defines: FileListController.sizeColumnsToFit
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListColumnFit.swift.md
import AppKit

extension FileListController {
    func sizeColumnsToFit() {
        let cellFont = NSFont.systemFont(ofSize: Metrics.fileFontSize)
        let headerFont = NSFont.systemFont(ofSize: Metrics.headerFontSize)
        for (column, kind) in columnKinds {
            let widest = rows.map { Self.width(of: cellText(for: $0, kind), font: cellFont) }.max() ?? 0
            // Name cells: check box inset 18, icon 16, gap 4, text, trailing 4. Text cells: 6 on each side.
            let content = kind == .name ? 18 + 16 + 4 + widest + 4 : 6 + widest + 6
            let inset = (column.headerCell as? ExplorerHeaderCell)?.leadingInset ?? 7
            let header = inset + Self.width(of: column.headerCell.stringValue, font: headerFont) + 6
            column.width = max(column.minWidth, ceil(max(content, header)) + 2)
        }
    }

    private static func width(of text: String, font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}
