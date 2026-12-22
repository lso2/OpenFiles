// FileRowView.swift
// Row background for the details list: flat accent fills for hover and selection, and the item check box's visibility.
// Exists to draw Explorer's row selection: a light accent fill, with no border and no color change in the text.
// Defines: FileRowView
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileRowView.swift.md
import AppKit

final class FileRowView: NSTableRowView {
    static let identifier = NSUserInterfaceItemIdentifier("FileRowView")

    var isHovered = false {
        didSet {
            guard oldValue != isHovered else { return }
            needsDisplay = true
            updateCheckBox()
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        identifier = Self.identifier
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // A row view scrolled out while hovered is reused for another row, which the pointer is not over.
    override func prepareForReuse() {
        super.prepareForReuse()
        isHovered = false
    }

    override var isSelected: Bool {
        didSet { updateCheckBox() }
    }

    // Unemphasized rows keep the text in its normal color when selected.
    override var isEmphasized: Bool {
        get { false }
        set {}
    }

    // Cell views are added after the row view is made, and again when a cell is reused.
    override func didAddSubview(_ subview: NSView) {
        super.didAddSubview(subview)
        updateCheckBox()
    }

    /// With item check boxes on, Explorer shows a row's check box while the row is hovered or selected.
    private func updateCheckBox() {
        let shown = SettingsStore.shared.current.itemCheckBoxes && (isHovered || isSelected)
        for case let cell as FileNameCell in subviews {
            cell.showCheckBox(shown, checked: isSelected)
        }
    }

    override func drawBackground(in dirtyRect: NSRect) {
        Theme.fileListBackground.setFill()
        bounds.fill()
        if isHovered && !isSelected {
            Theme.hoverFill.setFill()
            bounds.fill()
        }
    }

    override func drawSelection(in dirtyRect: NSRect) {
        Theme.activeFill.setFill()
        bounds.fill()
    }
}
