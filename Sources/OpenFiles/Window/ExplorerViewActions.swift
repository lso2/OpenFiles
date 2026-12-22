// ExplorerViewActions.swift
// The View tab commands: navigation pane, size all columns to fit, item check boxes, and hide selected items.
// Exists to connect the View tab's buttons and the View menu to the window's list and settings through actions.
// Defines: ExplorerWindowController View actions (toggleNavigationPane, sizeColumnsToFit, toggleItemCheckBoxes,
//          hideSelectedItems)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerViewActions.swift.md
import AppKit

extension ExplorerWindowController {
    /// Shows or collapses the QuickPane pane, the window's navigation pane.
    @objc func toggleNavigationPane(_ sender: Any?) {
        SettingsStore.shared.update { $0.sidebarCollapsed.toggle() }
    }

    @objc func sizeColumnsToFit(_ sender: Any?) {
        content.fileList.sizeColumnsToFit()
    }

    @objc func toggleItemCheckBoxes(_ sender: Any?) {
        SettingsStore.shared.update { $0.itemCheckBoxes.toggle() }
    }

    /// Explorer's Hide selected items: sets the hidden flag on the selection, or clears it when all are hidden.
    @objc func hideSelectedItems(_ sender: Any?) {
        let items = selectedItems
        guard !items.isEmpty else { return }
        let hide = !items.allSatisfy(Self.isHidden)
        var failures: [FileOperationFailure] = []
        for item in items {
            var url = item
            var values = URLResourceValues()
            values.isHidden = hide
            do {
                try url.setResourceValues(values)
            } catch {
                failures.append(FileOperationFailure(path: item.path, error: error))
            }
        }
        ErrorAlert.show(operation: hide ? "Hide" : "Unhide", failures: failures, window: window)
        reloadSelecting(items)
    }

    private static func isHidden(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isHiddenKey]))?.isHidden == true
    }
}
