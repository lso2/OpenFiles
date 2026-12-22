// ExplorerViewMenus.swift
// The menu of the View tab's Navigation pane button.
// Exists to build the View tab's menus apart from its button list, the same split as ExplorerHomeMenus.swift.
// Defines: ExplorerWindowController View menus (navigationPaneMenu)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerViewMenus.swift.md
import AppKit

extension ExplorerWindowController {
    /// Explorer's Navigation pane menu, with the one item that applies here; validateMenuItem sets its checkmark.
    func navigationPaneMenu() -> NSMenu {
        let menu = NSMenu()
        let item = NSMenuItem(title: "Navigation pane", action: #selector(toggleNavigationPane(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }
}
