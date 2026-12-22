// FileCells.swift
// Builds and reuses the cell views of the details list.
// Exists to give the name cell (icon and text) and the text cells Explorer's measured insets.
// Defines: FileCells, FileNameCell, FileTextCell
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileCells.swift.md
import AppKit

enum FileCells {
    static func nameCell(in tableView: NSTableView) -> FileNameCell {
        tableView.makeView(withIdentifier: FileNameCell.identifier, owner: nil) as? FileNameCell ?? FileNameCell()
    }

    static func textCell(in tableView: NSTableView, alignment: NSTextAlignment) -> FileTextCell {
        let identifier = alignment == .right ? FileTextCell.rightIdentifier : FileTextCell.leftIdentifier
        return tableView.makeView(withIdentifier: identifier, owner: nil) as? FileTextCell
            ?? FileTextCell(alignment: alignment)
    }
}

final class FileNameCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("FileNameCell")
    private let iconView = NSImageView()
    private let label = NSTextField(labelWithString: "")
    /// Explorer's item check box, in the inset left of the icon. It is made by the first showCheckBox call that shows it.
    private var checkBox: NSButton?

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        iconView.imageScaling = .scaleProportionallyUpOrDown
        label.font = .systemFont(ofSize: Metrics.fileFontSize)
        label.textColor = Theme.textPrimary
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for view in [iconView, label] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        imageView = iconView
        textField = label
        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// `faded` draws the icon at half opacity, as Explorer shows items waiting on the clipboard as a Cut.
    func show(name: String, icon: NSImage, faded: Bool) {
        label.stringValue = name
        iconView.image = icon
        iconView.alphaValue = faded ? 0.5 : 1
    }

    func showCheckBox(_ shown: Bool, checked: Bool) {
        guard shown || checkBox != nil else { return }
        let box = checkBox ?? makeCheckBox()
        box.isHidden = !shown
        box.state = checked ? .on : .off
    }

    private func makeCheckBox() -> NSButton {
        let box = NSButton(checkboxWithTitle: "", target: self, action: #selector(checkBoxClicked(_:)))
        box.setAccessibilityLabel("Select")
        box.translatesAutoresizingMaskIntoConstraints = false
        addSubview(box)
        NSLayoutConstraint.activate([
            box.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 1),
            box.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        checkBox = box
        return box
    }

    // The check box adds its row to the selection or takes it out, leaving the other rows selected.
    @objc private func checkBoxClicked(_ sender: NSButton) {
        var view = superview
        while let current = view, !(current is NSTableView) {
            view = current.superview
        }
        guard let table = view as? NSTableView else { return }
        let row = table.row(for: self)
        guard row >= 0 else { return }
        var rows = table.selectedRowIndexes
        if rows.contains(row) { rows.remove(row) } else { rows.insert(row) }
        table.selectRowIndexes(rows, byExtendingSelection: false)
    }
}

final class FileTextCell: NSTableCellView {
    static let leftIdentifier = NSUserInterfaceItemIdentifier("FileTextCellLeft")
    static let rightIdentifier = NSUserInterfaceItemIdentifier("FileTextCellRight")
    private let label = NSTextField(labelWithString: "")

    init(alignment: NSTextAlignment) {
        super.init(frame: .zero)
        identifier = alignment == .right ? Self.rightIdentifier : Self.leftIdentifier
        label.font = .systemFont(ofSize: Metrics.fileFontSize)
        label.textColor = Theme.textPrimary
        label.alignment = alignment
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func show(_ text: String) {
        label.stringValue = text
    }
}
