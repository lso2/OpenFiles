// ExplorerHomeMenus.swift
// The menus of the Home tab's Move to, Copy to, Delete, New item, and Open buttons.
// Exists to build each menu from the window's state at the moment the menu is opened.
// Defines: ExplorerWindowController Home menus (destinationMenu, deleteMenu, newItemMenu, openWithMenu)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerHomeMenus.swift.md
import AppKit

extension ExplorerWindowController {
    /// Move to or Copy to: this window's recent locations, Desktop, Documents, and Downloads, then Choose location.
    func destinationMenu(_ kind: FileOperationKind) -> NSMenu {
        let action = kind == .move ? #selector(moveItems(_:)) : #selector(copyItems(_:))
        let menu = NSMenu()
        for folder in destinationFolders() {
            let item = menuItem(FileManager.default.displayName(atPath: folder.path), action)
            item.representedObject = folder
            item.image = IconCache.menuIcon(forPath: folder.path)
            menu.addItem(item)
        }
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        menu.addItem(menuItem("Choose location…", action))
        return menu
    }

    // Recent locations first, then the standard folders, without the open folder or a repeat.
    private func destinationFolders() -> [URL] {
        let fileManager = FileManager.default
        let standard = [FileManager.SearchPathDirectory.desktopDirectory, .documentDirectory, .downloadsDirectory]
            .compactMap { fileManager.urls(for: $0, in: .userDomainMask).first }
        var seen: Set<String> = [currentFolder.path]
        var folders: [URL] = []
        for folder in history.recent + standard where !seen.contains(folder.standardizedFileURL.path) {
            seen.insert(folder.standardizedFileURL.path)
            folders.append(folder)
        }
        return folders
    }

    func deleteMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(menuItem("Move to Trash", #selector(moveToTrash(_:))))
        menu.addItem(menuItem("Delete Immediately…", #selector(deleteImmediately(_:))))
        return menu
    }

    func newItemMenu() -> NSMenu {
        let menu = NSMenu()
        let folder = menuItem("Folder", #selector(newFolder(_:)))
        folder.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
        menu.addItem(folder)
        let text = menuItem("Text Document", #selector(newTextDocument(_:)))
        text.image = NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)
        menu.addItem(text)
        return menu
    }

    /// The apps that open the first selected item, its default app first, then Other to choose one.
    func openWithMenu() -> NSMenu {
        let menu = NSMenu()
        guard let first = selectedItems.first else { return menu }
        let workspace = NSWorkspace.shared
        let defaultApp = workspace.urlForApplication(toOpen: first)
        var seen: Set<String> = []
        for app in [defaultApp].compactMap({ $0 }) + workspace.urlsForApplications(toOpen: first)
        where !seen.contains(app.standardizedFileURL.path) {
            seen.insert(app.standardizedFileURL.path)
            let name = FileManager.default.displayName(atPath: app.path)
            let item = menuItem(app == defaultApp ? "\(name) (default)" : name, #selector(openWithApp(_:)))
            item.representedObject = app
            let icon = workspace.icon(forFile: app.path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
        }
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        menu.addItem(menuItem("Other…", #selector(openWithApp(_:))))
        return menu
    }

    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }
}
