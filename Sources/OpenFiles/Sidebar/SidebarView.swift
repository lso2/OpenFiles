// SidebarView.swift
// The QuickPane pane in an Explorer window: title header, then scrolling groups and the This Mac section.
// Exists to stack the pane's parts as SidebarControl.xaml does, rebuilding when groups or volumes change.
// Defines: SidebarView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarView.swift.md
import AppKit

final class SidebarView: NSView {
    var onNavigate: ((URL) -> Void)?
    var onOpenInNewWindow: ((URL) -> Void)?
    var onToggleCollapse: (() -> Void)?
    private let header = SidebarHeaderView()
    private let headerRule = SeparatorLine(verticalMargin: 0)
    private let scrollView = NSScrollView()
    private let content = FlippedView()
    private let sections = NSStackView()
    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []

    init() {
        super.init(frame: .zero)
        header.onToggle = { [weak self] in self?.onToggleCollapse?() }
        sections.orientation = .vertical
        sections.spacing = 0
        sections.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(sections)
        scrollView.documentView = content
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(header)
        addSubview(headerRule)
        addSubview(scrollView)
        let clip = scrollView.contentView
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerRule.topAnchor.constraint(equalTo: header.bottomAnchor),
            headerRule.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerRule.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: headerRule.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            content.topAnchor.constraint(equalTo: clip.topAnchor),
            content.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            content.widthAnchor.constraint(equalTo: clip.widthAnchor),
            sections.topAnchor.constraint(equalTo: content.topAnchor, constant: 6),
            sections.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sections.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            sections.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
        ])
        rebuild()
        observe()
        registerForDraggedTypes([.paneItem])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.sidebarBackground.setFill()
        bounds.fill()
    }

    func setCollapsed(_ collapsed: Bool) {
        header.setCollapsed(collapsed)
        headerRule.isHidden = collapsed
        scrollView.isHidden = collapsed
    }

    /// Removes the notification observers; the window controller calls this when its window closes.
    func detach() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        workspaceObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers.removeAll()
        workspaceObservers.removeAll()
    }

    private func observe() {
        observers.append(NotificationCenter.default.addObserver(
            forName: .groupsChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        })
        let volumeEvents = [
            NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
            NSWorkspace.didRenameVolumeNotification,
        ]
        for name in volumeEvents {
            workspaceObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.rebuild() }
            })
        }
    }

    private func rebuild() {
        for view in sections.arrangedSubviews {
            sections.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        let actions = SidebarActions(
            navigate: { [weak self] url in self?.onNavigate?(url) },
            openInNewWindow: { [weak self] url in self?.onOpenInNewWindow?(url) },
            pin: { [weak self] urls, group in
                do {
                    try GroupStore.shared.addPins(urls, to: group)
                } catch {
                    ErrorAlert.show(operation: "Pin", path: group.folder.path, error: error, window: self?.window)
                }
            })
        let groups = GroupStore.shared.groups
        for (index, group) in groups.enumerated() {
            if index > 0 { add(SeparatorLine(verticalMargin: 6)) }
            add(GroupBlockView(group: group, actions: actions))
        }
        if groups.isEmpty { add(AddGroupRow()) }
        add(SeparatorLine(verticalMargin: 6))
        add(PlacesSectionView(actions: actions))
        add(SeparatorLine(verticalMargin: 6))
        add(ThisMacSectionView(actions: actions))
    }

    // MARK: Pane drags outside the groups

    // A tab dropped outside the groups becomes its own group, as in GroupSection.xaml.cs OnRootDrop.
    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        draggedTab(sender) == nil ? [] : .move
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        draggedTab(sender) == nil ? [] : .move
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let found = draggedTab(sender) else { return false }
        GroupMenu.run("Make tab its own group", found.group, window) {
            try GroupStore.shared.moveTabToNewGroup(found.tab, from: found.group)
        }
        return true
    }

    private func draggedTab(_ info: any NSDraggingInfo) -> (group: PinnedGroup, tab: PinnedTab)? {
        guard case .tab(let folder) = PaneDragItem(pasteboard: info.draggingPasteboard),
              let found = GroupStore.shared.tabPlace(folder: folder), found.tab.folder != found.group.folder else { return nil }
        return found
    }

    private func add(_ view: NSView) {
        sections.addArrangedSubview(view)
        view.leadingAnchor.constraint(equalTo: sections.leadingAnchor).isActive = true
        view.trailingAnchor.constraint(equalTo: sections.trailingAnchor).isActive = true
    }
}
