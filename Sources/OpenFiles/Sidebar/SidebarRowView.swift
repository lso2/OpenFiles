// SidebarRowView.swift
// One folder or file row in the pane: chevron, 16-point icon, 12-point name, and the hover fill.
// Exists to reproduce the row in FolderTreeNode.cs (padding 6,4,8,4, 14-point indent per level, chevron shown on hover).
// Defines: SidebarRowView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarRowView.swift.md
import AppKit

final class SidebarRowView: NSView {
    var onClick: (() -> Void)?
    var onToggle: (() -> Void)?
    var menuProvider: (() -> NSMenu?)?
    /// The folder that file drops onto this row go into; nil leaves the row closed to drops.
    var dropFolder: URL? {
        didSet {
            if dropFolder == nil { unregisterDraggedTypes() } else { registerForDraggedTypes([.fileURL]) }
        }
    }
    /// The group a pin row belongs to, shown as "Pin to" in the drop menu. Choosing that item calls `onPin`.
    var pinGroupName: String?
    var onPin: (([URL]) -> Void)?
    /// The pin dragged with a pin row inside the pane; nil on rows that are not pins.
    var paneDragItem: PaneDragItem?
    private let dragStart = PaneDragStart()
    var dropHighlighted = false {
        didSet { needsDisplay = true }
    }
    private let chevron = ChevronView(expanded: false)
    private let iconView = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let canExpand: Bool
    private var expanded = false
    private var hoverArea: NSTrackingArea?
    private var hovering = false {
        didSet {
            needsDisplay = true
            updateChevron()
        }
    }

    init(title: String, icon: NSImage?, level: Int, canExpand: Bool) {
        self.canExpand = canExpand
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        iconView.image = icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        label.stringValue = title
        label.font = .systemFont(ofSize: Metrics.sidebarFontSize)
        label.textColor = Theme.textPrimary
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        chevron.onClick = { [weak self] in self?.onToggle?() }
        for view in [iconView, label] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        addSubview(chevron)
        let indent = 6 + CGFloat(level) * Metrics.sidebarIndent
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Metrics.sidebarRowHeight),
            chevron.leadingAnchor.constraint(equalTo: leadingAnchor, constant: indent),
            chevron.widthAnchor.constraint(equalToConstant: 18),
            chevron.topAnchor.constraint(equalTo: topAnchor),
            chevron.bottomAnchor.constraint(equalTo: bottomAnchor),
            iconView.leadingAnchor.constraint(equalTo: chevron.trailingAnchor, constant: 2),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        updateChevron()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func setExpanded(_ value: Bool) {
        expanded = value
        chevron.expanded = value
        updateChevron()
    }

    private func updateChevron() {
        chevron.isHidden = !canExpand || !(hovering || expanded)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
    }

    // A row under a file drag takes QuickPane's ItemActiveBackground; a hovered row takes ItemHoverBackground.
    override func draw(_ dirtyRect: NSRect) {
        guard hovering || dropHighlighted else { return }
        (dropHighlighted ? Theme.activeFill : Theme.hoverFill).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).fill()
    }

    override func mouseDown(with event: NSEvent) {
        dragStart.press(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if let paneDragItem { dragStart.drag(event, from: self, item: paneDragItem) }
    }

    override func mouseUp(with event: NSEvent) {
        guard !dragStart.release() else { return }
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }
}
