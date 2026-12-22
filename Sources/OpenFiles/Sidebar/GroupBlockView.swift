// GroupBlockView.swift
// One pinned group in the pane: its header (tab strip or single header) and the active tab's pins.
// Exists to reproduce GroupSection.xaml.cs AddGroup, where a one-tab group reads as a plain list.
// Defines: GroupBlockView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/GroupBlockView.swift.md
import AppKit
import UniformTypeIdentifiers

final class GroupBlockView: NSView {
    private let group: PinnedGroup
    private let stack = NSStackView()
    private var pinNodes: [SidebarTreeNode] = []
    private var activeTab: PinnedTab?
    private var line: DropLineView?

    init(group: PinnedGroup, actions: SidebarActions) {
        self.group = group
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        let store = GroupStore.shared
        let expanded = store.isExpanded(group)
        let activeIndex = store.activeTabIndex(of: group)
        add(GroupHeaderDropZone(wrapping: makeHeader(expanded: expanded, activeIndex: activeIndex), group: group) { urls in
            actions.pin(urls, group)
        })
        line = DropLineView.attach(to: self)
        registerForDraggedTypes([.paneItem])
        guard expanded, group.tabs.indices.contains(activeIndex) else { return }
        let tab = group.tabs[activeIndex]
        activeTab = tab
        for pin in tab.pins {
            let icon = pin.target.map { IconCache.icon(forPath: $0.path) } ?? NSWorkspace.shared.icon(for: .folder)
            let node = SidebarTreeNode(
                title: pin.displayName, url: pin.target, link: pin.linkURL, icon: icon, level: 0,
                isFolder: pin.isFolder, exists: pin.exists, actions: actions,
                place: PinPlace(group: group, tab: tab, pin: pin))
            pinNodes.append(node)
            add(node)
        }
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// The tab strip for a group with tabs, or a single header showing the one tab's name.
    private func makeHeader(expanded: Bool, activeIndex: Int) -> NSView {
        let store = GroupStore.shared
        let group = self.group
        if group.tabs.count > 1 {
            let tabRow = TabRowView(tabNames: group.tabs.map(\.name), activeIndex: activeIndex, expanded: expanded)
            tabRow.onToggle = { store.setExpanded(!expanded, of: group) }
            tabRow.onSelectTab = { index in store.setActiveTab(index, of: group) }
            tabRow.onAddTab = { [weak self] in self?.addTab() }
            tabRow.menuProvider = { [weak self] in GroupMenu.make(group: group, window: self?.window) }
            tabRow.tabMenuProvider = { [weak self] index in
                group.tabs.indices.contains(index) ? TabMenu.make(tab: group.tabs[index], group: group, window: self?.window) : nil
            }
            tabRow.onRenameTab = { [weak self] index in
                if group.tabs.indices.contains(index) { TabMenu.rename(group.tabs[index], in: group, window: self?.window) }
            }
            tabRow.paneDragItem = .group(group.folder)
            tabRow.setTabDragItems(group.tabs.map { .tab($0.folder) })
            return tabRow
        }
        let single = SectionHeaderView(title: group.tabs.first?.name ?? group.name, expanded: expanded)
        single.onToggle = { store.setExpanded(!expanded, of: group) }
        single.menuProvider = { [weak self] in GroupMenu.make(group: group, window: self?.window) }
        single.paneDragItem = .group(group.folder)
        return single
    }

    private func add(_ view: NSView) {
        stack.addArrangedSubview(view)
        view.leadingAnchor.constraint(equalTo: stack.leadingAnchor).isActive = true
        view.trailingAnchor.constraint(equalTo: stack.trailingAnchor).isActive = true
    }

    private func addTab() {
        guard let name = TextPrompt.ask("New tab name") else { return }
        GroupMenu.run("New tab", group, window) { try GroupStore.shared.addTab(named: name, to: group) }
    }

    // MARK: Pane drags over the pins

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        update(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        update(sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        line?.hide()
    }

    override func draggingEnded(_ sender: any NSDraggingInfo) {
        line?.hide()
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        line?.hide()
        let store = GroupStore.shared
        let window = self.window
        let group = self.group
        switch PaneDragItem(pasteboard: sender.draggingPasteboard) {
        case .pin(let link):
            guard let place = store.pinPlace(link: link), let tab = activeTab else { return false }
            let index = pinDropIndex(for: sender, moving: place)
            GroupMenu.run("Move pin", group, window) { try store.placePin(place.pin, into: tab, at: index) }
            return true
        case .group(let folder):
            // A group dropped over another group's pins is placed right after that group, as in EnableItemsDrop.
            guard let dragged = store.group(folder: folder), dragged.folder != group.folder else { return false }
            let others = store.groups.filter { $0.folder != dragged.folder }
            let position = (others.firstIndex { $0.folder == group.folder } ?? others.count - 1) + 1
            GroupMenu.run("Move group", dragged, window) { try store.placeGroup(dragged, at: position) }
            return true
        case .tab, nil:
            return false
        }
    }

    private func update(_ info: any NSDraggingInfo) -> NSDragOperation {
        line?.hide()
        switch PaneDragItem(pasteboard: info.draggingPasteboard) {
        case .pin:
            guard activeTab != nil else { return [] }
            line?.showHorizontal(at: lineY(forPinIndex: pinLineIndex(for: info)))
            return .move
        case .group(let folder):
            guard folder.path != group.folder.path else { return [] }
            line?.showHorizontal(at: 1)
            return .move
        case .tab, nil:
            return []
        }
    }

    /// The number of pin rows whose middle is above the pointer, which is where the drop line is drawn.
    private func pinLineIndex(for info: any NSDraggingInfo) -> Int {
        let y = convert(info.draggingLocation, from: nil).y
        return pinNodes.filter { convert($0.bounds, from: $0).midY > y }.count
    }

    /// The pin's position after the drop. Its old place is taken out first, and a pin moved down in its own tab is
    /// placed one index earlier.
    private func pinDropIndex(for info: any NSDraggingInfo, moving place: PinPlace) -> Int {
        let index = pinLineIndex(for: info)
        guard place.tab.folder == activeTab?.folder,
              let old = place.tab.pins.firstIndex(where: { $0.linkURL == place.pin.linkURL }), old < index else { return index }
        return index - 1
    }

    /// Line position in this view: the top edge of the pin row at `index`, or the bottom edge of the last one.
    private func lineY(forPinIndex index: Int) -> CGFloat {
        if pinNodes.indices.contains(index) { return convert(pinNodes[index].bounds, from: pinNodes[index]).maxY }
        guard let last = pinNodes.last else { return 1 }
        return convert(last.bounds, from: last).minY
    }
}
