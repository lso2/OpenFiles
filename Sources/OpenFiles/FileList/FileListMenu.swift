// FileListMenu.swift
// The details list's context menus: one for the clicked items, one for the empty area of the open folder.
// Exists to reproduce Explorer's right-click menus with this app's commands.
// Defines: FileListController context menus (configureContextMenu, menuNeedsUpdate)
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileListMenu.swift.md
import AppKit

extension FileListController: NSMenuDelegate {
    func configureContextMenu() {
        let menu = NSMenu()
        menu.delegate = self
        tableView.menu = menu
    }

    // FileTableView.rightMouseDown has set the selection and focus before the menu asks for its items.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let row = tableView.contextRow
        if row >= 0 && row < rows.count {
            addSelectionItems(to: menu)
        } else {
            addFolderItems(to: menu)
        }
    }

    private func addSelectionItems(to menu: NSMenu) {
        let selected = tableView.selectedRowIndexes.compactMap { $0 < rows.count ? rows[$0] : nil }
        let urls = selected.map(\.url)
        let window = tableView.window
        let singleFolder = selected.count == 1 && selected[0].isFolder ? selected[0].url : nil
        menu.addItem(ClosureMenuItem.make("Open", bold: true) { [weak self] in self?.openSelection() })
        if let singleFolder {
            menu.addItem(ClosureMenuItem.make("Open in New Window") { [weak self] in
                self?.onOpenInNewWindow?(singleFolder)
            })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("Pin to QuickPane") { GroupPicker.show(pinning: urls, window: window) })
        menu.addItem(.separator())
        menu.addItem(responderItem("Cut", #selector(ExplorerWindowController.cut(_:))))
        menu.addItem(responderItem("Copy", #selector(ExplorerWindowController.copy(_:))))
        if let singleFolder, FilePasteboard.shared.canPaste {
            menu.addItem(ClosureMenuItem.make("Paste") { [weak self] in self?.onPasteInto?(singleFolder) })
        }
        menu.addItem(.separator())
        if let folder {
            menu.addItem(ClosureMenuItem.make("Make Alias") {
                _ = FileCommands.makeAliases(of: urls, in: folder, window: window)
            })
        }
        menu.addItem(responderItem("Move to Trash", #selector(ExplorerWindowController.moveToTrash(_:))))
        menu.addItem(responderItem("Rename", #selector(ExplorerWindowController.renameSelection(_:))))
        menu.addItem(.separator())
        menu.addItem(responderItem("Copy Path", #selector(ExplorerWindowController.copyPath(_:))))
    }

    private func addFolderItems(to menu: NSMenu) {
        let view = NSMenu()
        view.addItem(responderItem("Hidden Items", #selector(ExplorerWindowController.toggleHiddenItems(_:))))
        view.addItem(responderItem("File Name Extensions", #selector(ExplorerWindowController.toggleFileNameExtensions(_:))))
        menu.addItem(submenuItem("View", view))
        menu.addItem(submenuItem("Sort by", sortMenu()))
        menu.addItem(responderItem("Refresh", #selector(ExplorerWindowController.refresh(_:))))
        menu.addItem(.separator())
        menu.addItem(responderItem("Paste", #selector(ExplorerWindowController.paste(_:))))
        // The key window titles this item from the undo history, as in "Undo Rename".
        menu.addItem(responderItem("Undo", Selector(("undo:"))))
        menu.addItem(.separator())
        menu.addItem(responderItem("New Folder", #selector(ExplorerWindowController.newFolder(_:))))
    }

    /// Shared by the empty-area context menu and the View tab's Sort by button.
    func sortMenu() -> NSMenu {
        let menu = NSMenu()
        let columns: [(FileSortColumn, String)] = [(.name, "Name"), (.modified, "Date modified"), (.type, "Type"), (.size, "Size")]
        for (column, title) in columns {
            let item = ClosureMenuItem.make(title) { [weak self] in
                guard let self else { return }
                self.sort(by: FileSortOrder(column: column, ascending: self.sortOrder.ascending))
            }
            item.state = sortOrder.column == column ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for (ascending, title) in [(true, "Ascending"), (false, "Descending")] {
            let item = ClosureMenuItem.make(title) { [weak self] in
                guard let self else { return }
                self.sort(by: FileSortOrder(column: self.sortOrder.column, ascending: ascending))
            }
            item.state = sortOrder.ascending == ascending ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    /// An item with no target: AppKit sends it up the responder chain to the window, which validates it.
    private func responderItem(_ title: String, _ action: Selector) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: "")
    }

    private func submenuItem(_ title: String, _ submenu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }
}
