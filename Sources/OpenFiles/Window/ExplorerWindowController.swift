// ExplorerWindowController.swift
// Navigation state and actions for one Explorer window.
// Exists to route buttons, keys, typed paths, and pane clicks through one navigate call.
// Defines: ExplorerWindowController
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerWindowController.swift.md
import AppKit

final class ExplorerWindowController: NSWindowController, NSWindowDelegate {
    private static let frameName = "ExplorerWindow"

    var onClose: (() -> Void)?
    private(set) var currentFolder: URL
    private(set) var history = NavigationHistory()
    let content: ExplorerWindowContent
    let openNewWindow: (URL) -> Void
    private(set) var loadTask: Task<Void, Never>?
    /// The search this window shows, from the search box; nil while it shows a folder.
    var activeSearch: ActiveSearch?
    private var settingsObserver: NSObjectProtocol?
    private var pasteboardObserver: NSObjectProtocol?
    private var fileOperationObserver: NSObjectProtocol?
    private var folderWatcher: FolderEventWatcher?
    /// Undo for text typed into this window's fields, kept apart from the app-wide file history.
    private let textUndoManager = UndoManager()
    /// Selected, and `afterReload` run, when the next reload of the open folder finishes.
    private var pendingSelection: [URL] = []
    private var afterReload: (() -> Void)?

    init(folder: URL, selecting: [URL], openNewWindow: @escaping (URL) -> Void) {
        currentFolder = folder.standardizedFileURL
        self.openNewWindow = openNewWindow
        let content = ExplorerWindowContent()
        self.content = content
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.minSize = NSSize(width: 640, height: 400)
        window.contentView = content
        if !window.setFrameUsingName(Self.frameName) { window.center() }
        // Cascades from the frontmost Explorer window, which exists even while another app is active and holds the key window.
        if let front = NSApp.orderedWindows.first(where: { $0.windowController is ExplorerWindowController }) {
            window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: front.frame.minX, y: front.frame.maxY)))
        }
        super.init(window: window)
        window.delegate = self
        wireContent()
        navigate(to: currentFolder, kind: .new, selecting: selecting)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // MARK: Wiring

    private func wireContent() {
        let nav = content.navRow
        nav.backButton.target = self
        nav.backButton.action = #selector(goBack(_:))
        nav.forwardButton.target = self
        nav.forwardButton.action = #selector(goForward(_:))
        nav.recentButton.target = self
        nav.recentButton.action = #selector(showRecentMenu(_:))
        nav.upButton.target = self
        nav.upButton.action = #selector(goUp(_:))
        nav.breadcrumb.onNavigate = { [weak self] url in self?.navigate(to: url, kind: .new, selecting: []) }
        nav.breadcrumb.onTypedPath = { [weak self] url in self?.openTypedPath(url) }
        nav.breadcrumb.onCommand = { [weak self] command in self?.runAddressCommand(command) }
        nav.breadcrumb.onRefresh = { [weak self] in self?.refresh(nil) }
        nav.searchBox.onSearch = { [weak self] text in self?.search(text) }
        nav.searchBox.onClear = { [weak self] in self?.closeSearch(nil) }
        nav.searchBox.onCommit = { text in SettingsStore.shared.rememberSearch(text) }

        let list = content.fileList
        list.onOpenFolder = { [weak self] url in self?.navigate(to: url, kind: .new, selecting: []) }
        list.onBack = { [weak self] in self?.goBack(nil) }
        list.onForward = { [weak self] in self?.goForward(nil) }
        list.onUp = { [weak self] in self?.goUp(nil) }
        list.onSelectionChange = { [weak self] summary in
            self?.content.statusBar.show(summary)
            self?.content.ribbon.refreshStates()
        }
        list.onRename = { [weak self] url, typed, isFolder in self?.renameItem(url, typed: typed, isFolder: isFolder) }
        list.onRequestReload = { [weak self] in self?.refresh(nil) }
        list.onOpenInNewWindow = { [weak self] url in self?.openNewWindow(url) }
        list.onPasteInto = { [weak self] folder in self?.paste(into: folder) }
        list.onDropFiles = { [weak self] sources, folder, operation in
            DropActions.perform(sources, into: folder, operation: operation, window: self?.window) { arrived in
                self?.showArrived(arrived, in: folder)
            }
        }

        content.sidebar.onNavigate = { [weak self] url in self?.navigate(to: url, kind: .new, selecting: []) }
        content.sidebar.onOpenInNewWindow = { [weak self] url in self?.openNewWindow(url) }

        content.ribbon.setTabs([ExplorerHomeTab.make(for: self), ExplorerViewTab.make(for: self)])
        content.ribbon.fileMenuProvider = { [weak self] in self?.fileMenu() }

        settingsObserver = NotificationCenter.default.addObserver(
            forName: .settingsChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.applySettings() }
        }
        // Paste and Paste alias follow the clipboard.
        pasteboardObserver = NotificationCenter.default.addObserver(
            forName: .filePasteboardChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.content.ribbon.refreshStates() }
        }
        // Search results are not watched for changes; after a file operation they are read again.
        fileOperationObserver = NotificationCenter.default.addObserver(
            forName: .fileOperationFinished, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isSearching else { return }
                self.content.fileList.refreshResults(selecting: [])
            }
        }
    }

    private func applySettings() {
        content.applySidebarSettings()
        content.applyRibbonSettings()
        content.fileList.applySettings()
        content.ribbon.refreshStates()
    }

    // MARK: Navigation

    /// During a search, a reload runs the search again and any other move ends the search first.
    func navigate(to url: URL, kind: NavigationKind, selecting: [URL]) {
        if isSearching {
            guard kind != .reload else {
                searchAgain()
                return
            }
            stopSearch()
        }
        let target = url.standardizedFileURL
        let previous = currentFolder
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.content.fileList.show(folder: target, selecting: selecting)
                self.commit(kind, from: previous, to: target)
            } catch is CancellationError {
                Log.debug("navigation to \(target.path) replaced by a newer one")
            } catch {
                ErrorAlert.show(operation: "Open folder", path: target.path, error: error, window: self.window)
            }
        }
    }

    private func commit(_ kind: NavigationKind, from previous: URL, to folder: URL) {
        history.record(kind, from: previous, to: folder)
        if folderWatcher == nil || folder.path != currentFolder.path {
            folderWatcher?.stop()
            folderWatcher = FolderEventWatcher(path: folder.path) { [weak self] paths in self?.folderChanged(paths) }
        }
        currentFolder = folder
        window?.title = FileManager.default.displayName(atPath: folder.path)
        window?.representedURL = folder
        content.navRow.searchBox.setPlaceholder(FileManager.default.displayName(atPath: folder.path))
        // A reload keeps the breadcrumb, along with a path being typed into it during a live refresh.
        if kind != .reload { content.navRow.breadcrumb.show(folder) }
        content.navRow.backButton.isEnabled = history.backTarget != nil
        content.navRow.forwardButton.isEnabled = history.forwardTarget != nil
        content.navRow.upButton.isEnabled = folder.path != "/"
        // A reload, including a live refresh, leaves keyboard focus where it is.
        if kind != .reload { content.fileList.focus() }
        applyPendingSelection(sameFolder: previous.path == folder.path)
        content.ribbon.refreshStates()
    }

    /// Reloads the open folder, then selects `urls` and runs `action` once their rows exist. During a search the
    /// results are read again and `urls` selected; `action` is not run there, and its callers, New folder and New
    /// item, are disabled during a search.
    func reloadSelecting(_ urls: [URL], then action: (() -> Void)? = nil) {
        if isSearching {
            content.fileList.refreshResults(selecting: urls)
            return
        }
        pendingSelection = urls
        afterReload = action
        navigate(to: currentFolder, kind: .reload, selecting: [])
    }

    private func applyPendingSelection(sameFolder: Bool) {
        guard !pendingSelection.isEmpty || afterReload != nil else { return }
        let urls = pendingSelection
        let action = afterReload
        pendingSelection = []
        afterReload = nil
        guard sameFolder else { return }
        content.fileList.select(urls: urls)
        action?()
    }

    // Live refresh: reload in place, or go up when the open folder is gone, as Explorer does. During a search
    // these events are ignored, and the results are read again after each file operation.
    private func folderChanged(_ paths: [String]) {
        guard !isSearching else { return }
        guard paths.contains(where: { FolderChangeFilter.affectsListing($0, folder: currentFolder) }) else { return }
        if FileManager.default.fileExists(atPath: currentFolder.path) {
            navigate(to: currentFolder, kind: .reload, selecting: [])
        } else {
            var parent = currentFolder.deletingLastPathComponent()
            while parent.path != "/" && !FileManager.default.fileExists(atPath: parent.path) {
                parent = parent.deletingLastPathComponent()
            }
            Log.info("open folder \(currentFolder.path) does not exist; going to \(parent.path)")
            navigate(to: parent, kind: .new, selecting: [])
        }
    }

    private func openTypedPath(_ url: URL) {
        do {
            // Throws the error the alert shows for a path with nothing at it.
            _ = try url.checkResourceIsReachable()
            if FolderCheck.isFolder(url) {
                navigate(to: url, kind: .new, selecting: [])
            } else {
                NSWorkspace.shared.open(url)
            }
        } catch {
            ErrorAlert.show(operation: "Open address", path: url.path, error: error, window: window)
            content.navRow.breadcrumb.show(currentFolder)
        }
    }

    /// Runs a command typed alone in the address bar, then gives the focus back to the file list.
    private func runAddressCommand(_ command: AddressCommand) {
        switch command {
        case .terminal: openTerminalHere(nil)
        }
        content.fileList.focus()
    }

    // MARK: Actions

    /// During a search, Back closes the search and shows the folder searched, as Explorer's does.
    @objc func goBack(_ sender: Any?) {
        if isSearching {
            closeSearch(sender)
            return
        }
        guard let target = history.backTarget else { return }
        navigate(to: target, kind: .back, selecting: [])
    }

    @objc func goForward(_ sender: Any?) {
        guard let target = history.forwardTarget else { return }
        navigate(to: target, kind: .forward, selecting: [])
    }

    @objc func goUp(_ sender: Any?) {
        guard currentFolder.path != "/" else { return }
        navigate(to: currentFolder.deletingLastPathComponent(), kind: .new, selecting: [currentFolder])
    }

    @objc func refresh(_ sender: Any?) {
        navigate(to: currentFolder, kind: .reload, selecting: [])
    }

    @objc func editAddress(_ sender: Any?) {
        content.navRow.breadcrumb.beginEditing()
    }

    @objc func toggleHiddenItems(_ sender: Any?) {
        SettingsStore.shared.update { $0.showHiddenItems.toggle() }
    }

    @objc func toggleFileNameExtensions(_ sender: Any?) {
        SettingsStore.shared.update { $0.showFileNameExtensions.toggle() }
    }

    @objc func toggleRibbon(_ sender: Any?) {
        SettingsStore.shared.update { $0.ribbonMinimized.toggle() }
    }

    @objc func showRecentMenu(_ sender: Any?) {
        let menu = NSMenu()
        for url in history.recent {
            let item = NSMenuItem(title: FileManager.default.displayName(atPath: url.path),
                                  action: #selector(openRecentItem(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.image = IconCache.menuIcon(forPath: url.path)
            menu.addItem(item)
        }
        let button = content.navRow.recentButton
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 2), in: button)
    }

    @objc func openRecentItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        navigate(to: url, kind: .new, selecting: [])
    }

    // Mouse buttons 4 and 5 arrive here when no view under the pointer handles them.
    override func otherMouseDown(with event: NSEvent) {
        switch event.buttonNumber {
        case 3: goBack(nil)
        case 4: goForward(nil)
        default: super.otherMouseDown(with: event)
        }
    }

    // MARK: Undo

    // Text being typed undoes within its field; everywhere else, undo reaches the app-wide file history.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        window.firstResponder is NSTextView ? textUndoManager : FileOperationCoordinator.shared.undoManager
    }

    // MARK: NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        window?.saveFrame(usingName: Self.frameName)
    }

    func windowDidResize(_ notification: Notification) {
        window?.saveFrame(usingName: Self.frameName)
    }

    // Covers a clipboard change made in another app while this window was in the background.
    func windowDidBecomeKey(_ notification: Notification) {
        content.ribbon.refreshStates()
    }

    func windowWillClose(_ notification: Notification) {
        activeSearch?.session.cancel()
        content.ribbon.closeDropDown()
        loadTask?.cancel()
        folderWatcher?.stop()
        if let settingsObserver { NotificationCenter.default.removeObserver(settingsObserver) }
        if let pasteboardObserver { NotificationCenter.default.removeObserver(pasteboardObserver) }
        if let fileOperationObserver { NotificationCenter.default.removeObserver(fileOperationObserver) }
        content.sidebar.detach()
        onClose?()
    }
}
