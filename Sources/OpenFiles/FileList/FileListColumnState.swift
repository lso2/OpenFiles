// FileListColumnState.swift
// Saves the details list's column widths, column order, and sort in settings.json, and applies them to a new window.
// Exists to store the list layout in settings.json, as the spec asks.
// Defines: FileListController column state methods (extension)
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListColumnState.swift.md
import AppKit

extension FileListController {
    /// Applies the saved layout and sort. With no layout saved yet, the layout from NSTableView's autosave is read once and saved.
    func restoreColumnState() {
        let saved = settings.current
        if saved.columnOrder.isEmpty {
            // Naming the table loads the columns NSTableView autosave stored under that name in the user defaults.
            tableView.autosaveTableColumns = true
            tableView.autosaveName = "FileListColumns"
            tableView.autosaveName = nil
            tableView.autosaveTableColumns = false
            saveColumnLayout()
        } else {
            for (position, identifier) in saved.columnOrder.enumerated() where position < tableView.numberOfColumns {
                let index = tableView.column(withIdentifier: NSUserInterfaceItemIdentifier(identifier))
                if index >= 0, index != position { tableView.moveColumn(index, toColumn: position) }
            }
            for column in tableView.tableColumns {
                if let width = saved.columnWidths[column.identifier.rawValue] { column.width = CGFloat(width) }
            }
        }
        let column = FileSortColumn(rawValue: saved.sortColumn) ?? .name
        sort(by: FileSortOrder(column: column == .folder ? .name : column, ascending: saved.sortAscending))
    }

    /// Saves the widths and order shown now. The saved width of a column not shown now, such as Folder, is left as it is.
    func saveColumnLayout() {
        let columns = tableView.tableColumns
        let order = columns.map(\.identifier.rawValue).filter { $0 != FileSortColumn.folder.rawValue }
        settings.updateLayout { stored in
            stored.columnOrder = order
            for column in columns { stored.columnWidths[column.identifier.rawValue] = Double(column.width) }
        }
    }

    /// Saves a sort for new windows. A Folder sort exists only in search results and is not saved.
    func saveSortOrder(_ order: FileSortOrder) {
        guard order.column != .folder else { return }
        settings.updateLayout { stored in
            stored.sortColumn = order.column.rawValue
            stored.sortAscending = order.ascending
        }
    }

    /// The search results Folder column's saved width, or 260 before one is saved.
    var savedFolderColumnWidth: CGFloat {
        CGFloat(settings.current.columnWidths[FileSortColumn.folder.rawValue] ?? 260)
    }

    func tableViewColumnDidMove(_ notification: Notification) {
        scheduleColumnSave()
    }

    func tableViewColumnDidResize(_ notification: Notification) {
        scheduleColumnSave()
    }

    /// Dragging a divider resizes many times; the layout is written 0.3 seconds after the last change.
    private func scheduleColumnSave() {
        columnSaveTask?.cancel()
        columnSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.saveColumnLayout()
        }
    }
}
