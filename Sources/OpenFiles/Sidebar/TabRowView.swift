// TabRowView.swift
// Header row of a group with several tabs: chevron, sideways-scrolling tab strip, and the + button.
// Exists to reproduce GroupSection.xaml.cs BuildTabRow (margins 6,6,8,2, 18-point chevron area, bold 13-point +).
// Defines: TabRowView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/TabRowView.swift.md
import AppKit

final class TabRowView: NSView {
    var onToggle: (() -> Void)?
    var onSelectTab: ((Int) -> Void)?
    var onAddTab: (() -> Void)?
    /// The group's right-click menu, shown for the row outside the tabs.
    var menuProvider: (() -> NSMenu?)?
    /// The right-click menu of the tab at an index.
    var tabMenuProvider: ((Int) -> NSMenu?)?
    var onRenameTab: ((Int) -> Void)?
    /// The group dragged with this row from its chevron or the empty part of the strip, as in QuickPane.
    var paneDragItem: PaneDragItem?
    private let dragStart = PaneDragStart()
    private let chevron: ChevronView
    private let strip = NSStackView()
    private let scroller = TabStripScrollView()
    private let addButton = NavButton(title: "+", fontSize: 13)

    init(tabNames: [String], activeIndex: Int, expanded: Bool) {
        chevron = ChevronView(expanded: expanded)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        chevron.onClick = { [weak self] in self?.onToggle?() }

        strip.orientation = .horizontal
        strip.spacing = 0
        strip.alignment = .bottom
        strip.translatesAutoresizingMaskIntoConstraints = false
        for (index, name) in tabNames.enumerated() {
            let tab = TabButtonView(title: name, active: index == activeIndex)
            tab.onClick = { [weak self] in self?.onSelectTab?(index) }
            tab.onDoubleClick = { [weak self] in self?.onRenameTab?(index) }
            tab.menuProvider = { [weak self] in self?.tabMenuProvider?(index) }
            strip.addArrangedSubview(tab)
        }
        scroller.documentView = strip
        scroller.drawsBackground = false
        scroller.hasHorizontalScroller = false
        scroller.hasVerticalScroller = false
        scroller.horizontalScrollElasticity = .none
        scroller.verticalScrollElasticity = .none
        scroller.translatesAutoresizingMaskIntoConstraints = false

        addButton.attributedTitle = NSAttributedString(string: "+", attributes: [
            .font: NSFont.boldSystemFont(ofSize: 13),
            .foregroundColor: Theme.chevron,
        ])
        addButton.toolTip = "Add tab"
        addButton.target = self
        addButton.action = #selector(addClicked(_:))

        addSubview(chevron)
        addSubview(scroller)
        addSubview(addButton)
        let clip = scroller.contentView
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 27),
            chevron.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            chevron.widthAnchor.constraint(equalToConstant: 18),
            chevron.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            chevron.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            scroller.leadingAnchor.constraint(equalTo: chevron.trailingAnchor),
            scroller.trailingAnchor.constraint(equalTo: addButton.leadingAnchor),
            scroller.topAnchor.constraint(equalTo: chevron.topAnchor),
            scroller.bottomAnchor.constraint(equalTo: chevron.bottomAnchor),
            strip.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            strip.topAnchor.constraint(equalTo: clip.topAnchor),
            strip.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
            addButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            addButton.centerYAnchor.constraint(equalTo: chevron.centerYAnchor),
            addButton.widthAnchor.constraint(equalToConstant: 20),
            addButton.heightAnchor.constraint(equalToConstant: 19),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    @objc private func addClicked(_ sender: Any?) {
        onAddTab?()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        menuProvider?()
    }

    // Presses on the chevron and on the strip outside the tabs reach the row, which drags the whole group.
    override func mouseDown(with event: NSEvent) {
        dragStart.press(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if let paneDragItem { dragStart.drag(event, from: self, item: paneDragItem) }
    }

    override func mouseUp(with event: NSEvent) {
        _ = dragStart.release()
    }

    /// Sets each tab's pane drag item, in tab order.
    func setTabDragItems(_ items: [PaneDragItem]) {
        for (view, item) in zip(strip.arrangedSubviews, items) {
            (view as? TabButtonView)?.paneDragItem = item
        }
    }

    // MARK: Tab drops

    /// The position a tab dropped at `point` (row coordinates) takes: the number of tabs whose middle is left of it.
    func tabIndex(at point: NSPoint) -> Int {
        tabFrames().filter { $0.midX < point.x }.count
    }

    /// Row x coordinate of the drop line for a tab dropped at `index`: the left edge of the tab there, or the right edge of the last tab.
    func lineX(forTabIndex index: Int) -> CGFloat {
        let frames = tabFrames()
        if frames.indices.contains(index) { return frames[index].minX }
        return frames.last?.maxX ?? scroller.frame.minX
    }

    private func tabFrames() -> [NSRect] {
        strip.arrangedSubviews.map { convert($0.bounds, from: $0) }
    }
}
