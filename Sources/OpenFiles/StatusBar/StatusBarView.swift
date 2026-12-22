// StatusBarView.swift
// Bottom bar with the item count and the selection count and size.
// Exists to show Explorer's status line for the current folder.
// Defines: SelectionSummary, StatusBarView
// Notes: docs/notes/app/Sources/OpenFiles/StatusBar/StatusBarView.swift.md
import AppKit

nonisolated struct SelectionSummary: Sendable {
    let itemCount: Int
    let selectedCount: Int
    let selectedBytes: Int64
    let hasSelectedFiles: Bool
}

final class StatusBarView: NSView {
    private let label = NSTextField(labelWithString: "")
    private var summary = SelectionSummary(itemCount: 0, selectedCount: 0, selectedBytes: 0, hasSelectedFiles: false)
    /// Puts "Searching…" before the item count while a search runs.
    var isSearching = false {
        didSet { if oldValue != isSearching { show(summary) } }
    }

    init() {
        super.init(frame: .zero)
        label.font = .systemFont(ofSize: Metrics.statusFontSize)
        label.textColor = Theme.textPrimary
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func show(_ summary: SelectionSummary) {
        self.summary = summary
        var text = isSearching ? "Searching…     " : ""
        text += summary.itemCount == 1 ? "1 item" : "\(summary.itemCount.formatted()) items"
        if summary.selectedCount > 0 {
            text += "     "
            text += summary.selectedCount == 1 ? "1 item selected" : "\(summary.selectedCount.formatted()) items selected"
            if summary.hasSelectedFiles {
                text += "  " + FileFormat.summarySize(summary.selectedBytes)
            }
        }
        label.stringValue = text
    }

    // With views unclipped by default and dirty rects able to extend past them, fills use bounds.
    override func draw(_ dirtyRect: NSRect) {
        Theme.fileListBackground.setFill()
        bounds.fill()
    }
}
