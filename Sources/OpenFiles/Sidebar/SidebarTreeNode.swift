// SidebarTreeNode.swift
// A pane row plus its subfolder rows, which load on first expand and remember being open.
// Exists to reproduce FolderTreeNode.cs: lazy child loading off the main thread and the tree: expand key.
// Defines: SidebarTreeNode
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarTreeNode.swift.md
import AppKit

final class SidebarTreeNode: NSView {
    private let row: SidebarRowView
    private let stack = NSStackView()
    private let childStack = NSStackView()
    private let url: URL?
    private let link: URL?
    private let level: Int
    private let isFolder: Bool
    private let exists: Bool
    private let actions: SidebarActions
    private let place: PinPlace?
    private var loaded = false
    private var expanded = false

    /// `link` is the pin's alias file, or nil for rows that are folders themselves.
    /// `place` is set on pin rows: their menu edits the pin, and their drop menu can pin a dropped folder to its group.
    init(title: String, url: URL?, link: URL?, icon: NSImage?, level: Int,
         isFolder: Bool, exists: Bool, actions: SidebarActions, place: PinPlace? = nil) {
        self.url = url
        self.link = link
        self.level = level
        self.isFolder = isFolder
        self.exists = exists
        self.actions = actions
        self.place = place
        row = SidebarRowView(title: title, icon: icon, level: level, canExpand: isFolder && exists)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        row.alphaValue = exists ? 1 : 0.5
        row.toolTip = url.map { exists ? $0.path : $0.path + "  (target not found)" } ?? link?.path
        row.onClick = { [weak self] in self?.activate() }
        row.onToggle = { [weak self] in self?.toggle() }
        row.menuProvider = { [weak self] in self?.contextMenu() }
        if isFolder && exists { row.dropFolder = url }
        if let place {
            row.pinGroupName = place.group.name
            row.onPin = { urls in actions.pin(urls, place.group) }
            row.paneDragItem = .pin(place.pin.linkURL)
        }
        for view in [stack, childStack] {
            view.orientation = .vertical
            view.spacing = 0
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        for view in [row, childStack] {
            stack.addArrangedSubview(view)
            view.leadingAnchor.constraint(equalTo: stack.leadingAnchor).isActive = true
            view.trailingAnchor.constraint(equalTo: stack.trailingAnchor).isActive = true
        }
        // Detaching the hidden child stack leaves a collapsed node one row tall.
        stack.detachesHiddenViews = true
        childStack.isHidden = true
        if let url, isFolder, exists, UiStateStore.shared.flag("tree:" + url.path, default: false) {
            setExpanded(true)
        }
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // MARK: Click and expand

    private func activate() {
        guard let url else {
            reportUnresolvedLink()
            return
        }
        guard exists else {
            do {
                _ = try url.resourceValues(forKeys: [.isDirectoryKey])
            } catch {
                ErrorAlert.show(operation: "Open pin", path: url.path, error: error, window: window)
            }
            return
        }
        if isFolder { actions.navigate(url) } else { NSWorkspace.shared.open(url) }
    }

    private func reportUnresolvedLink() {
        guard let link else { return }
        do {
            _ = try AliasFile.resolve(link)
        } catch {
            ErrorAlert.show(operation: "Resolve pin", path: link.path, error: error, window: window)
        }
    }

    private func toggle() {
        guard let url else { return }
        setExpanded(!expanded)
        UiStateStore.shared.setFlag("tree:" + url.path, expanded)
    }

    func setExpanded(_ value: Bool) {
        expanded = value
        row.setExpanded(value)
        childStack.isHidden = !value
        if value && !loaded { loadChildren() }
    }

    private func loadChildren() {
        guard let url else { return }
        loaded = true
        Task { [weak self] in
            do {
                let folders = try await Task.detached(priority: .userInitiated) {
                    try SubfolderList.folders(in: url)
                }.value
                self?.showChildren(folders)
            } catch {
                Log.info("expanding \(url.path) returned \(error)")
            }
        }
    }

    private func showChildren(_ folders: [URL]) {
        for folder in folders {
            let child = SidebarTreeNode(
                title: FileManager.default.displayName(atPath: folder.path), url: folder, link: nil,
                icon: IconCache.icon(forPath: folder.path), level: level + 1,
                isFolder: true, exists: true, actions: actions)
            childStack.addArrangedSubview(child)
            child.leadingAnchor.constraint(equalTo: childStack.leadingAnchor).isActive = true
            child.trailingAnchor.constraint(equalTo: childStack.trailingAnchor).isActive = true
        }
    }

    // MARK: Context menu

    /// Open items for a row whose target exists, then PinMenu's items on a pin row, missing target or not.
    private func contextMenu() -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if let url, exists {
            menu.addItem(item("Open", #selector(openChosen(_:))))
            if isFolder { menu.addItem(item("Open in New Window", #selector(openInNewWindowChosen(_:)))) }
            menu.addItem(.separator())
            // A pin row is already pinned; folder rows under it and volume rows can be pinned.
            if link == nil {
                let window = self.window
                menu.addItem(ClosureMenuItem.make("Pin to QuickPane") { GroupPicker.show(pinning: [url], window: window) })
            }
            menu.addItem(item("Copy Path", #selector(copyPathChosen(_:))))
        }
        if let place {
            if !menu.items.isEmpty { menu.addItem(.separator()) }
            PinMenu.addItems(to: menu, place: place, window: window)
        }
        return menu.items.isEmpty ? nil : menu
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func openChosen(_ sender: Any?) {
        activate()
    }

    @objc private func openInNewWindowChosen(_ sender: Any?) {
        if let url { actions.openInNewWindow(url) }
    }

    @objc private func copyPathChosen(_ sender: Any?) {
        guard let url else { return }
        FileCommands.copyPaths([url])
    }
}
