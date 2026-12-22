// SectionHeaderView.swift
// Header for a section or a single-tab group: chevron and an uppercase 11-point semibold label.
// Exists to reproduce UiHelpers.BuildHeader from SidebarControl.xaml.cs (margins 6,6,8,4, 22-point chevron area).
// Defines: SectionHeaderView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SectionHeaderView.swift.md
import AppKit

final class SectionHeaderView: NSView {
    var onToggle: (() -> Void)?
    /// The right-click menu; a one-tab group's header shows GroupMenu, and section headers show none.
    var menuProvider: (() -> NSMenu?)?
    /// The group dragged with a one-tab group's header inside the pane; nil on section headers.
    var paneDragItem: PaneDragItem?
    private let dragStart = PaneDragStart()
    private let chevron: ChevronView
    private let label = NSTextField(labelWithString: "")

    init(title: String, expanded: Bool) {
        chevron = ChevronView(expanded: expanded)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = title.uppercased()
        label.font = .systemFont(ofSize: Metrics.sectionHeaderFontSize, weight: .semibold)
        label.textColor = Theme.textSecondary
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.translatesAutoresizingMaskIntoConstraints = false
        chevron.onClick = { [weak self] in self?.onToggle?() }
        addSubview(chevron)
        addSubview(label)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 26),
            chevron.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            chevron.widthAnchor.constraint(equalToConstant: 22),
            chevron.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            chevron.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            label.leadingAnchor.constraint(equalTo: chevron.trailingAnchor, constant: 2),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: chevron.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func setExpanded(_ value: Bool) {
        chevron.expanded = value
    }

    // A click anywhere on the header toggles it, as in QuickPane.
    override func mouseDown(with event: NSEvent) {
        dragStart.press(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if let paneDragItem { dragStart.drag(event, from: self, item: paneDragItem) }
    }

    override func mouseUp(with event: NSEvent) {
        guard !dragStart.release() else { return }
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onToggle?() }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }
}
