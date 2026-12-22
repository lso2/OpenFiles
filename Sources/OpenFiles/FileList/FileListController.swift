// FileListController.swift
// Data source and delegate of the details list, holding the current folder's rows.
// Exists to run loading, sorting, filtering, selection, and opening items on one row list.
// Defines: FileListController
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListController.swift.md
import AppKit

final class FileListController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let scrollView = NSScrollView()
    let tableView = FileTableView()
    var onOpenFolder: ((URL) -> Void)?
    var onBack: (() -> Void)?
    var onForward: (() -> Void)?
    var onUp: (() -> Void)?
    var onSelectionChange: ((SelectionSummary) -> Void)?
    /// The item, the text typed into its rename field, and whether it is a folder.
    var onRename: ((URL, String, Bool) -> Void)?
    var onRequestReload: (() -> Void)?
    /// Dropped files, the folder they were dropped into, and the operation DropRules chose.
    var onDropFiles: (([URL], URL, NSDragOperation) -> Void)?
    var onOpenInNewWindow: ((URL) -> Void)?
    /// Paste from a folder's context menu, into that folder.
    var onPasteInto: ((URL) -> Void)?

    private(set) var folder: URL?
    private var allItems: [FileItem] = []
    private(set) var rows: [FileItem] = []
    private(set) var sortOrder = FileSortOrder()
    private(set) var columnKinds: [NSTableColumn: FileSortColumn] = [:]
    let renameEditor = RenameEditor()
    /// Set when a folder reload is skipped during a rename. The reload runs when the rename ends.
    private var reloadSkippedDuringRename = false
    private var cutPaths: Set<String> = []
    /// The searched folder while the list shows search results; nil while it shows a folder.
    private(set) var resultsScope: URL?
    /// Every item the search has found so far, as read when each was found.
    private var resultsFound: [FileItem] = []
    /// Changes file operations made to results, by found path: the newer item, or nil for an item deleted or
    /// moved away.
    private var resultOverrides: [String: FileItem?] = [:]
    /// Raised by beginResults and endResults. A refresh started under an older value is dropped.
    private var resultsGeneration = 0
    /// Numbers of the last refresh started and the newest refresh kept. A refresh numbered below the kept one
    /// is dropped.
    private var refreshesStarted = 0
    private var refreshKept = 0
    /// Paths to select after the next results rebuild. With nil, the selection is unchanged.
    private var resultSelection: [String]?
    /// Set when a results rebuild is skipped during a rename. The rebuild runs when the rename ends.
    private var rebuildSkippedDuringRename = false
    /// Raised whenever the rows are replaced. A sort or rebuild started under an older value is dropped.
    private var rowsTicket = 0
    /// The delayed save of the column layout after a resize or move (FileListColumnState.swift).
    var columnSaveTask: Task<Void, Never>?
    /// Read for the View toggles, and written with the column layout and sort. Tests pass a store in their own folder.
    let settings: SettingsStore

    init(settings: SettingsStore = .shared) {
        self.settings = settings
        super.init()
        configureTable()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(cutStateMayHaveChanged(_:)), name: .filePasteboardChanged, object: nil)
        center.addObserver(self, selector: #selector(cutStateMayHaveChanged(_:)),
                           name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    private func configureTable() {
        tableView.style = .plain
        let header = ExplorerHeaderView(frame: NSRect(x: 0, y: 0, width: 600, height: Metrics.headerHeight))
        header.onCheckBoxClick = { [weak self] in self?.toggleSelectAll() }
        tableView.headerView = header
        tableView.rowHeight = Metrics.fileRowHeight
        tableView.intercellSpacing = .zero
        tableView.backgroundColor = Theme.fileListBackground
        tableView.gridStyleMask = []
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = true
        tableView.allowsColumnResizing = true
        tableView.allowsTypeSelect = true
        tableView.focusRingType = .none
        tableView.columnAutoresizingStyle = .noColumnAutoresizing
        addColumn(.name, title: "Name", width: 280, inset: 17)
        addColumn(.modified, title: "Date modified", width: 150, inset: 7)
        addColumn(.type, title: "Type", width: 160, inset: 7)
        addColumn(.size, title: "Size", width: 100, inset: 7)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(doubleClicked(_:))
        tableView.onOpenSelection = { [weak self] in self?.openSelection() }
        tableView.onSlowClick = { [weak self] in self?.beginRename(of: nil) }
        tableView.renameColumn = NSUserInterfaceItemIdentifier(FileSortColumn.name.rawValue)
        tableView.onBack = { [weak self] in self?.onBack?() }
        tableView.onForward = { [weak self] in self?.onForward?() }
        tableView.onUp = { [weak self] in self?.onUp?() }
        configureDragAndDrop()
        configureContextMenu()

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Theme.fileListBackground
        restoreColumnState()
    }

    private func addColumn(_ kind: FileSortColumn, title: String, width: CGFloat, inset: CGFloat) {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(kind.rawValue))
        let header = ExplorerHeaderCell(textCell: title)
        header.leadingInset = inset
        column.headerCell = header
        column.width = width
        column.minWidth = 40
        tableView.addTableColumn(column)
        columnKinds[column] = kind
    }

    // MARK: Loading

    /// Lists `folder` off the main thread, then shows it. Throws the directory read's NSError.
    func show(folder: URL, selecting: [URL]) async throws {
        let order = sortOrder
        let loaded = try await Task.detached(priority: .userInitiated) {
            FileSorter.sorted(try DirectoryLoader.load(folder), by: order)
        }.value
        try Task.checkCancellation()
        let sameFolder = self.folder?.path == folder.path
        if sameFolder && renameEditor.isActive {
            // Reloading the rows would end the rename the user is typing.
            reloadSkippedDuringRename = true
            return
        }
        let keep = sameFolder ? selectedPaths() : []
        let origin = scrollView.contentView.bounds.origin
        self.folder = folder
        rowsTicket += 1
        allItems = loaded
        applyFilter()
        if !selecting.isEmpty {
            select(paths: selecting.map(\.path))
        } else if sameFolder {
            select(paths: keep)
            scrollView.contentView.scroll(to: origin)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        } else {
            tableView.scrollRowToVisible(0)
        }
        publishSelection()
    }

    /// Re-applies the View menu toggles to the loaded rows.
    func applySettings() {
        let keep = selectedPaths()
        applyFilter()
        select(paths: keep)
        publishSelection()
    }

    func focus() {
        tableView.window?.makeFirstResponder(tableView)
    }

    private func applyFilter() {
        rows = settings.current.showHiddenItems ? allItems : allItems.filter { !$0.isHidden }
        cutPaths = FilePasteboard.shared.pendingCutPaths
        tableView.reloadData()
    }

    // Items cut in this app show faded until the Cut is pasted or replaced on the pasteboard.
    @objc private func cutStateMayHaveChanged(_ notification: Notification) {
        let paths = FilePasteboard.shared.pendingCutPaths
        guard paths != cutPaths, !renameEditor.isActive else { return }
        cutPaths = paths
        let column = tableView.column(withIdentifier: NSUserInterfaceItemIdentifier(FileSortColumn.name.rawValue))
        guard column >= 0, tableView.numberOfRows > 0 else { return }
        tableView.reloadData(forRowIndexes: IndexSet(integersIn: 0..<tableView.numberOfRows), columnIndexes: [column])
    }

    // MARK: Sorting

    func tableView(_ tableView: NSTableView, didClick tableColumn: NSTableColumn) {
        guard let kind = columnKinds[tableColumn] else { return }
        sort(by: FileSortOrder(column: kind, ascending: sortOrder.column == kind ? !sortOrder.ascending : true))
    }

    /// Re-sorts the rows off the main thread, with the selection unchanged. Used by the headers and the Sort by menu.
    func sort(by order: FileSortOrder) {
        sortOrder = order
        saveSortOrder(order)
        updateHeaderIndicators()
        if resultsScope != nil {
            Task { await rebuildResults() }
            return
        }
        let items = allItems
        let keep = selectedPaths()
        // When a folder load raises rowsTicket during this sort, the sorted rows are dropped.
        let ticket = rowsTicket
        Task { [weak self] in
            let sorted = await Task.detached(priority: .userInitiated) { FileSorter.sorted(items, by: order) }.value
            guard let self, self.sortOrder == order, self.rowsTicket == ticket else { return }
            self.allItems = sorted
            self.applyFilter()
            self.select(paths: keep)
            self.publishSelection()
        }
    }

    private func updateHeaderIndicators() {
        for (column, kind) in columnKinds {
            let indicator: ExplorerHeaderCell.SortIndicator =
                kind != sortOrder.column ? .none : (sortOrder.ascending ? .ascending : .descending)
            (column.headerCell as? ExplorerHeaderCell)?.indicator = indicator
        }
        tableView.headerView?.needsDisplay = true
    }

    // MARK: Table data

    func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn, let kind = columnKinds[tableColumn], row < rows.count else { return nil }
        let item = rows[row]
        switch kind {
        case .name:
            let cell = FileCells.nameCell(in: tableView)
            cell.show(name: cellText(for: item, kind), icon: IconCache.icon(for: item),
                      faded: cutPaths.contains(item.url.path))
            return cell
        case .modified, .type, .folder:
            let cell = FileCells.textCell(in: tableView, alignment: .left)
            cell.show(cellText(for: item, kind))
            return cell
        case .size:
            let cell = FileCells.textCell(in: tableView, alignment: .right)
            cell.show(cellText(for: item, kind))
            return cell
        }
    }

    /// The text `item` shows in the column of `kind`; Size all columns to fit measures the same text.
    func cellText(for item: FileItem, _ kind: FileSortColumn) -> String {
        switch kind {
        case .name: displayName(for: item)
        case .modified: FileFormat.date(item.modified)
        case .type: item.kind
        case .size: FileFormat.size(item.size)
        case .folder: (item.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        }
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        tableView.makeView(withIdentifier: FileRowView.identifier, owner: nil) as? FileRowView ?? FileRowView()
    }

    func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
        guard let tableColumn, columnKinds[tableColumn] == .name, row < rows.count else { return nil }
        return rows[row].name
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        publishSelection()
    }

    private func displayName(for item: FileItem) -> String {
        if item.isFolder || settings.current.showFileNameExtensions { return item.name }
        return UniqueName.split(item.name, hasExtension: true).base
    }

    // MARK: Selection

    var selectedURLs: [URL] {
        tableView.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0].url : nil }
    }

    func select(urls: [URL]) {
        select(paths: urls.map(\.path))
        publishSelection()
    }

    private func selectedPaths() -> [String] {
        tableView.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0].url.path : nil }
    }

    // Paths compare with their parent folders' symlinks resolved, as the file engine records them. Folder rows
    // share one parent, resolved once; search result rows have parents of their own.
    private func select(paths: [String]) {
        let wanted = Set(paths.map { FileOperationEngine.resolvedParent(URL(fileURLWithPath: $0)).path })
        let indexes: IndexSet
        if wanted.isEmpty {
            indexes = []
        } else if resultsScope != nil {
            indexes = IndexSet(rows.indices.filter { wanted.contains(FileOperationEngine.resolvedParent(rows[$0].url).path) })
        } else {
            let base = (folder ?? URL(fileURLWithPath: "/")).resolvingSymlinksInPath()
            indexes = IndexSet(rows.indices.filter {
                wanted.contains(base.appending(component: rows[$0].url.lastPathComponent).path)
            })
        }
        tableView.selectRowIndexes(indexes, byExtendingSelection: false)
        if let first = indexes.first { tableView.scrollRowToVisible(first) }
    }

    private func publishSelection() {
        let selected = tableView.selectedRowIndexes
        var bytes: Int64 = 0
        var hasFiles = false
        for index in selected where index < rows.count {
            if let size = rows[index].size {
                bytes += size
                hasFiles = true
            }
        }
        updateHeaderCheckBox()
        onSelectionChange?(SelectionSummary(
            itemCount: rows.count, selectedCount: selected.count, selectedBytes: bytes, hasSelectedFiles: hasFiles))
    }

    /// The Name header's check box while item check boxes are on: checked when every row is selected.
    private func updateHeaderCheckBox() {
        let nameColumn = columnKinds.first { $0.value == .name }?.key
        guard let cell = nameColumn?.headerCell as? ExplorerHeaderCell else { return }
        let allSelected = !rows.isEmpty && tableView.numberOfSelectedRows == rows.count
        let state: NSControl.StateValue? = settings.current.itemCheckBoxes ? (allSelected ? .on : .off) : nil
        guard cell.checkBoxState != state else { return }
        cell.checkBoxState = state
        tableView.headerView?.needsDisplay = true
    }

    /// The header check box: selects every row, or none when every row is selected.
    func toggleSelectAll() {
        if !rows.isEmpty && tableView.numberOfSelectedRows == rows.count {
            tableView.deselectAll(nil)
        } else {
            tableView.selectAll(nil)
        }
    }

    // MARK: Search results

    /// Empties the list and adds the Folder column for a search in `scope`.
    func beginResults(in scope: URL) {
        rowsTicket += 1
        resultsGeneration += 1
        resultsFound = []
        resultOverrides = [:]
        resultSelection = nil
        rebuildSkippedDuringRename = false
        if resultsScope == nil { addColumn(.folder, title: "Folder", width: savedFolderColumnWidth, inset: 7) }
        resultsScope = scope
        folder = scope
        allItems = []
        applyFilter()
        publishSelection()
    }

    /// Shows `items` with the changes made by file operations applied. Each update from the search contains every
    /// item found so far.
    func showResults(_ items: [FileItem]) async {
        guard resultsScope != nil else { return }
        resultsFound = items
        await rebuildResults()
    }

    /// Reads every result again off the main thread, at its last known path and then at its found path. Results at
    /// neither path are dropped. Afterwards `urls` are selected, or the selection is unchanged when `urls` is empty.
    /// Called after file operations during a search.
    func refreshResults(selecting urls: [URL]) {
        guard resultsScope != nil else { return }
        refreshesStarted += 1
        let refresh = refreshesStarted
        let generation = resultsGeneration
        let checks = resultsFound.map { result -> (foundPath: String, paths: [URL]) in
            guard let override = resultOverrides[result.url.path], let moved = override,
                  moved.url.path != result.url.path else { return (result.url.path, [result.url]) }
            return (result.url.path, [moved.url, result.url])
        }
        Task { [weak self] in
            let fresh = await Task.detached(priority: .userInitiated) {
                checks.map { check in check.paths.first(where: UniqueName.isTaken).map(DirectoryLoader.item) }
            }.value
            guard let self, generation == self.resultsGeneration, refresh > self.refreshKept else { return }
            self.refreshKept = refresh
            for (check, item) in zip(checks, fresh) {
                self.resultOverrides[check.foundPath] = .some(item)
            }
            if !urls.isEmpty { self.resultSelection = urls.map(\.path) }
            await self.rebuildResults()
        }
    }

    /// After a rename in search results, shows the item now at `new` in the row of `old`, selected.
    func replaceResult(_ old: URL, with new: URL) async {
        guard resultsScope != nil else { return }
        // A result renamed before is stored under the path the search found it at.
        let foundPath = Self.current(resultsFound, with: resultOverrides)
            .first { $0.item.url.path == old.path }?.foundPath ?? old.path
        resultOverrides[foundPath] = .some(DirectoryLoader.item(new))
        resultSelection = [new.path]
        await rebuildResults()
    }

    /// Removes the Folder column; the window then shows its folder again with show(folder:selecting:).
    func endResults() {
        guard resultsScope != nil else { return }
        rowsTicket += 1
        resultsGeneration += 1
        resultsScope = nil
        resultsFound = []
        resultOverrides = [:]
        resultSelection = nil
        rebuildSkippedDuringRename = false
        if let column = columnKinds.first(where: { $0.value == .folder })?.key {
            tableView.removeTableColumn(column)
            columnKinds[column] = nil
        }
        if sortOrder.column == .folder {
            sortOrder.column = .name
            updateHeaderIndicators()
        }
    }

    /// Runs the results rebuild or the folder reload skipped while the rename field was open.
    func runSkippedUpdates() {
        if rebuildSkippedDuringRename {
            rebuildSkippedDuringRename = false
            Task { await rebuildResults() }
        }
        if reloadSkippedDuringRename {
            reloadSkippedDuringRename = false
            onRequestReload?()
        }
    }

    /// Sorts the found results, with their overrides applied, off the main thread and shows them. This rebuild is
    /// dropped when a newer one starts. During a rename it is skipped and run when the rename ends.
    private func rebuildResults() async {
        guard !renameEditor.isActive else {
            rebuildSkippedDuringRename = true
            return
        }
        rowsTicket += 1
        let ticket = rowsTicket
        let found = resultsFound, overrides = resultOverrides, order = sortOrder
        let sorted = await Task.detached(priority: .userInitiated) {
            FileSorter.sorted(Self.current(found, with: overrides).map { $0.item }, by: order)
        }.value
        guard ticket == rowsTicket, resultsScope != nil else { return }
        guard !renameEditor.isActive else {
            rebuildSkippedDuringRename = true
            return
        }
        let keep = resultSelection ?? selectedPaths()
        resultSelection = nil
        allItems = sorted
        applyFilter()
        select(paths: keep)
        publishSelection()
    }

    /// Each found result with its override applied, paired with the path it was found at. Results deleted or moved
    /// away are left out, as is a second result for one path.
    private nonisolated static func current(_ found: [FileItem], with overrides: [String: FileItem?])
        -> [(foundPath: String, item: FileItem)] {
        var paths = Set<String>()
        return found.compactMap { result -> (foundPath: String, item: FileItem)? in
            let item: FileItem?
            if let override = overrides[result.url.path] { item = override } else { item = result }
            guard let item, paths.insert(item.url.path).inserted else { return nil }
            return (result.url.path, item)
        }
    }

    // MARK: Opening

    @objc private func doubleClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard row >= 0, row < rows.count else { return }
        open(rows[row])
    }

    func openSelection() {
        let items = tableView.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0] : nil }
        if items.count == 1, let item = items.first {
            open(item)
        } else {
            for item in items where !item.isFolder { launch(item.url) }
        }
    }

    private func open(_ item: FileItem) {
        if item.isFolder {
            onOpenFolder?(item.url)
        } else if item.isAlias {
            openAlias(item.url)
        } else {
            launch(item.url)
        }
    }

    private func openAlias(_ url: URL) {
        do {
            let target = try URL(resolvingAliasFileAt: url, options: [.withoutUI])
            let values = try target.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if values.isDirectory == true && values.isPackage != true {
                onOpenFolder?(target)
            } else {
                launch(target)
            }
        } catch {
            ErrorAlert.show(operation: "Open alias", path: url.path, error: error, window: tableView.window)
        }
    }

    private func launch(_ url: URL) {
        let window = tableView.window
        NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                ErrorAlert.show(operation: "Open", path: url.path, error: error, window: window)
            }
        }
    }
}
