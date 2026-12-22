// FileListRename.swift
// Starts the inline rename of one row of the details list.
// Exists to give F2, the Rename menu item, the context menu, and New folder one rename field.
// Defines: FileListController.beginRename(of:)
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListRename.swift.md
import AppKit

extension FileListController {
    /// Renames the row for `url`, or the single selected row when `url` is nil.
    func beginRename(of url: URL?) {
        let row: Int
        if let url {
            // With two items of one name possible in search results, rows are matched by path.
            let wanted = FileOperationEngine.resolvedParent(url).path
            row = rows.firstIndex { FileOperationEngine.resolvedParent($0.url).path == wanted } ?? -1
        } else {
            row = tableView.selectedRowIndexes.count == 1 ? tableView.selectedRow : -1
        }
        guard row >= 0, row < rows.count, !renameEditor.isActive else { return }
        tableView.selectRowIndexes([row], byExtendingSelection: false)
        tableView.scrollRowToVisible(row)
        let column = tableView.column(withIdentifier: NSUserInterfaceItemIdentifier(FileSortColumn.name.rawValue))
        guard column >= 0,
              let cell = tableView.view(atColumn: column, row: row, makeIfNecessary: true) as? NSTableCellView,
              let field = cell.textField else { return }
        let item = rows[row]
        let editing = RenameRules.editingText(
            for: item.name, isFolder: item.isFolder,
            extensionsShown: settings.current.showFileNameExtensions)
        renameEditor.begin(field: field, text: editing.text, selectedLength: editing.selectedLength) { [weak self] typed in
            self?.onRename?(item.url, typed, item.isFolder)
        } onEnd: { [weak self] in
            guard let self else { return }
            self.focus()
            self.runSkippedUpdates()
        }
    }
}
