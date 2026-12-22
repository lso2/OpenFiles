// FileListDragDrop.swift
// Dragging rows out of the details list, and dropping files onto a folder row or into the open folder.
// Exists to support drags between the list and Finder, other apps, or other windows, with operations from DropRules.
// Defines: FileListController drag and drop (configureDragAndDrop and the table's drag data source methods)
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListDragDrop.swift.md
import AppKit

extension FileListController {
    func configureDragAndDrop() {
        tableView.registerForDraggedTypes([.fileURL])
        tableView.setDraggingSourceOperationMask([.copy, .move, .link, .generic, .delete], forLocal: false)
        tableView.setDraggingSourceOperationMask([.copy, .move, .link, .generic], forLocal: true)
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (any NSPasteboardWriting)? {
        guard row < rows.count else { return nil }
        return rows[row].url as NSURL
    }

    func tableView(_ tableView: NSTableView, validateDrop info: any NSDraggingInfo, proposedRow row: Int,
                   proposedDropOperation dropOperation: NSTableView.DropOperation) -> NSDragOperation {
        guard let sources = DropRules.fileURLs(from: info),
              let target = dropTarget(row: row, dropOperation: dropOperation, sources: sources) else { return [] }
        if target != folderRow(row, dropOperation) {
            // Anything but a folder row takes the drop into the open folder, shown on the whole list.
            tableView.setDropRow(-1, dropOperation: .on)
        }
        let operation = DropRules.operation(info: info, sources: sources, destination: target)
        // Explorer refuses a move into the folder the items are already in, a drop that would change nothing.
        let targetPath = target.standardizedFileURL.path
        if operation == .move,
           sources.allSatisfy({ $0.deletingLastPathComponent().standardizedFileURL.path == targetPath }) {
            return []
        }
        return operation
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: any NSDraggingInfo, row: Int,
                   dropOperation: NSTableView.DropOperation) -> Bool {
        guard let sources = DropRules.fileURLs(from: info),
              let target = dropTarget(row: row, dropOperation: dropOperation, sources: sources) else { return false }
        let operation = DropRules.operation(info: info, sources: sources, destination: target)
        guard !operation.isEmpty else { return false }
        onDropFiles?(sources, target, operation)
        return true
    }

    /// The folder row under the drop, or nil for any other position.
    private func folderRow(_ row: Int, _ dropOperation: NSTableView.DropOperation) -> URL? {
        guard dropOperation == .on, row >= 0, row < rows.count, rows[row].isFolder else { return nil }
        return rows[row].url
    }

    /// A folder row that is not one of the dragged items, else the open folder. With no open folder in search
    /// results, only folder rows take drops there.
    private func dropTarget(row: Int, dropOperation: NSTableView.DropOperation, sources: [URL]) -> URL? {
        if let row = folderRow(row, dropOperation), !sources.contains(where: { $0.path == row.path }) { return row }
        return resultsScope == nil ? folder : nil
    }
}
