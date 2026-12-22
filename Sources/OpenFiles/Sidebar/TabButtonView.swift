// TabButtonView.swift
// One tab in a group's tab strip: 12-point name, with a 2-point accent bar under the active tab.
// Exists to reproduce GroupSection.xaml.cs BuildTabButton (semibold primary text when active, secondary text otherwise).
// Defines: TabButtonView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/TabButtonView.swift.md
import AppKit

final class TabButtonView: NSView {
    var onClick: (() -> Void)?
    /// A double-click renames the tab, as in QuickPane's BuildTabButton.
    var onDoubleClick: (() -> Void)?
    var menuProvider: (() -> NSMenu?)?
    /// The tab dragged with this button inside the pane.
    var paneDragItem: PaneDragItem?
    private let dragStart = PaneDragStart()
    private let label = NSTextField(labelWithString: "")
    private let active: Bool

    init(title: String, active: Bool) {
        self.active = active
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = title
        label.font = .systemFont(ofSize: Metrics.tabFontSize, weight: active ? .semibold : .regular)
        label.textColor = active ? Theme.textPrimary : Theme.textSecondary
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.topAnchor.constraint(equalTo: topAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard active else { return }
        Theme.accent.setFill()
        let bar = NSRect(x: 6, y: 0, width: max(0, bounds.width - 12), height: 2)
        NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
    }

    override func mouseDown(with event: NSEvent) {
        dragStart.press(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if let paneDragItem { dragStart.drag(event, from: self, item: paneDragItem) }
    }

    override func mouseUp(with event: NSEvent) {
        guard !dragStart.release(), bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        if event.clickCount == 2 { onDoubleClick?() } else { onClick?() }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }
}
