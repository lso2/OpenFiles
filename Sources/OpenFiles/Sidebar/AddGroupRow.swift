// AddGroupRow.swift
// The "+  Add group" row the pane shows when there are no groups.
// Exists to reproduce GroupSection.xaml.cs BuildAddGroupRow: 12-point secondary text, padding 8,6,8,6, and the hover fill.
// Defines: AddGroupRow
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/AddGroupRow.swift.md
import AppKit

final class AddGroupRow: NSView {
    private let label = NSTextField(labelWithString: "+  Add group")
    private var hoverArea: NSTrackingArea?
    private var hovering = false {
        didSet { needsDisplay = true }
    }

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 12)
        label.textColor = Theme.textSecondary
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering else { return }
        Theme.hoverFill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).fill()
    }

    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)),
              let name = TextPrompt.ask("New group name") else { return }
        do {
            _ = try GroupStore.shared.createGroup(named: name)
            GroupStore.shared.rescan()
        } catch {
            ErrorAlert.show(operation: "New group", path: AppPaths.groupsFolder.path, error: error, window: window)
        }
    }
}
