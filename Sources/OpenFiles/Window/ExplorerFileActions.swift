// ExplorerFileActions.swift
// The window's file commands, which act on its list selection and its open folder.
// Exists to connect one window's menu items, keys, and context menus to the file commands through one set of actions.
// Defines: ExplorerWindowController file actions (cut, copy, paste, copyPath, newFolder, renameSelection,
//          moveToTrash, deleteImmediately, paste(into:), showArrived, renameItem)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerFileActions.swift.md
import AppKit

extension ExplorerWindowController {
    var selectedItems: [URL] {
        content.fileList.selectedURLs
    }

    @objc func cut(_ sender: Any?) {
        FilePasteboard.shared.write(selectedItems, cut: true)
    }

    @objc func copy(_ sender: Any?) {
        FilePasteboard.shared.write(selectedItems, cut: false)
    }

    @objc func paste(_ sender: Any?) {
        paste(into: currentFolder)
    }

    @objc func copyPath(_ sender: Any?) {
        FileCommands.copyPaths(selectedItems)
    }

    @objc func newFolder(_ sender: Any?) {
        guard let folder = FileCommands.newFolder(in: currentFolder, window: window) else { return }
        reloadSelecting([folder]) { [weak self] in self?.content.fileList.beginRename(of: folder) }
    }

    @objc func renameSelection(_ sender: Any?) {
        content.fileList.beginRename(of: nil)
    }

    @objc func moveToTrash(_ sender: Any?) {
        FileOperationCoordinator.shared.moveToTrash(selectedItems, window: window)
    }

    @objc func deleteImmediately(_ sender: Any?) {
        FileOperationCoordinator.shared.deleteImmediately(selectedItems, window: window)
    }

    /// Pastes into `folder`: a Cut from this app moves the items, anything else copies them.
    func paste(into folder: URL) {
        guard let pasted = FilePasteboard.shared.read() else { return }
        let request = FileOperationRequest(kind: pasted.isCut ? .move : .copy, sources: pasted.urls, destination: folder)
        FileOperationCoordinator.shared.transfer(request, window: window) { [weak self] arrived in
            if pasted.isCut { FilePasteboard.shared.finishCut() }
            self?.showArrived(arrived, in: folder)
        }
    }

    /// Selects items that arrived in this window's open folder, as Explorer does after a paste or a drop.
    func showArrived(_ urls: [URL], in folder: URL) {
        guard folder.standardizedFileURL.path == currentFolder.path else { return }
        reloadSelecting(urls)
    }

    func renameItem(_ url: URL, typed: String, isFolder: Bool) {
        guard let renamed = FileCommands.rename(url, typed: typed, isFolder: isFolder, window: window) else { return }
        if isSearching {
            Task { await content.fileList.replaceResult(url, with: renamed) }
        } else {
            reloadSelecting([renamed])
        }
    }
}
