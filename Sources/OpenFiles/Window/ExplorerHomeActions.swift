// ExplorerHomeActions.swift
// The Home tab commands the menu bar lacks: pin, paste alias, move to, copy to, new text document, open, open with,
// and the selection commands.
// Exists to connect the Home tab's buttons and menus to this window's selection and open folder through actions.
// Defines: ExplorerWindowController Home actions (pinToQuickPane, pasteAlias, moveItems, copyItems, newTextDocument,
//          openSelectedItems, openWithApp, selectAllItems, selectNone, invertSelection)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerHomeActions.swift.md
import AppKit
import UniformTypeIdentifiers

extension ExplorerWindowController {
    /// Pins the selection, or the open folder when nothing is selected, as Explorer's Pin to Quick access does.
    @objc func pinToQuickPane(_ sender: Any?) {
        let items = selectedItems
        GroupPicker.show(pinning: items.isEmpty ? [currentFolder] : items, window: window)
    }

    /// Makes aliases of the items on the clipboard in the open folder, Explorer's Paste shortcut.
    @objc func pasteAlias(_ sender: Any?) {
        guard let pasted = FilePasteboard.shared.read() else { return }
        let made = FileCommands.makeAliases(of: pasted.urls, in: currentFolder, window: window)
        if !made.isEmpty { reloadSelecting(made) }
    }

    /// Sent by the Move to menu: the item's folder, or a folder chosen in a panel for Choose location.
    @objc func moveItems(_ sender: Any?) {
        transferSelection(.move, sender: sender)
    }

    /// Sent by the Copy to menu, with the same folders as Move to.
    @objc func copyItems(_ sender: Any?) {
        transferSelection(.copy, sender: sender)
    }

    private func transferSelection(_ kind: FileOperationKind, sender: Any?) {
        let sources = selectedItems
        guard !sources.isEmpty else { return }
        let run: @MainActor (URL) -> Void = { [weak self] destination in
            let request = FileOperationRequest(kind: kind, sources: sources, destination: destination)
            FileOperationCoordinator.shared.transfer(request, window: self?.window)
        }
        if let folder = (sender as? NSMenuItem)?.representedObject as? URL {
            run(folder)
            return
        }
        let verb = kind == .move ? "Move" : "Copy"
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = currentFolder
        panel.prompt = verb
        panel.message = "\(verb) \(FileOperationCoordinator.itemPhrase(sources.count)) to the folder you choose."
        present(panel) { url in run(url) }
    }

    @objc func newTextDocument(_ sender: Any?) {
        guard let file = FileCommands.newTextDocument(in: currentFolder, window: window) else { return }
        reloadSelecting([file]) { [weak self] in self?.content.fileList.beginRename(of: file) }
    }

    /// Opens the selection as a double-click does.
    @objc func openSelectedItems(_ sender: Any?) {
        content.fileList.openSelection()
    }

    /// Sent by the Open menu: opens the selection with the item's app, or an app chosen in a panel for Other.
    @objc func openWithApp(_ sender: Any?) {
        let items = selectedItems
        guard !items.isEmpty else { return }
        if let app = (sender as? NSMenuItem)?.representedObject as? URL {
            open(items, with: app)
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Open"
        panel.message = "Choose an app to open \(FileOperationCoordinator.itemPhrase(items.count))."
        present(panel) { [weak self] app in self?.open(items, with: app) }
    }

    private func open(_ items: [URL], with app: URL) {
        let window = self.window
        NSWorkspace.shared.open(items, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                ErrorAlert.show(operation: "Open with \(app.path)", path: items[0].path, error: error, window: window)
            }
        }
    }

    /// Shows `panel` as a sheet on this window and passes the chosen URL to `chosen`.
    private func present(_ panel: NSOpenPanel, chosen: @escaping @MainActor (URL) -> Void) {
        guard let window else {
            if panel.runModal() == .OK, let url = panel.url { chosen(url) }
            return
        }
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            chosen(url)
        }
    }

    // MARK: Select

    @objc func selectAllItems(_ sender: Any?) {
        content.fileList.tableView.selectAll(nil)
    }

    @objc func selectNone(_ sender: Any?) {
        content.fileList.tableView.deselectAll(nil)
    }

    @objc func invertSelection(_ sender: Any?) {
        let table = content.fileList.tableView
        let all = IndexSet(integersIn: 0..<table.numberOfRows)
        table.selectRowIndexes(all.subtracting(table.selectedRowIndexes), byExtendingSelection: false)
    }
}
