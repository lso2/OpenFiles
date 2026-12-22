// TabMenu.swift
// Right-click menu of a tab: Rename Tab, Move Tab Left, Move Tab Right, Make Tab Its Own Group, Delete Tab.
// Exists to reproduce GroupSection.xaml.cs BuildTabMenu.
// Defines: TabMenu
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/TabMenu.swift.md
import AppKit

enum TabMenu {
    static func make(tab: PinnedTab, group: PinnedGroup, window: NSWindow?) -> NSMenu {
        let store = GroupStore.shared
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(ClosureMenuItem.make("Rename Tab…") { rename(tab, in: group, window: window) })
        menu.addItem(.separator())
        let index = group.tabs.firstIndex { $0.folder == tab.folder } ?? 0
        let left = ClosureMenuItem.make("Move Tab Left") {
            GroupMenu.run("Move tab left", group, window) { try store.moveTab(tab, in: group, by: -1) }
        }
        left.isEnabled = index > 0
        menu.addItem(left)
        let right = ClosureMenuItem.make("Move Tab Right") {
            GroupMenu.run("Move tab right", group, window) { try store.moveTab(tab, in: group, by: 1) }
        }
        right.isEnabled = index < group.tabs.count - 1
        menu.addItem(right)
        menu.addItem(ClosureMenuItem.make("Make Tab Its Own Group") {
            GroupMenu.run("Make tab its own group", group, window) { try store.moveTabToNewGroup(tab, from: group) }
        })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("Delete Tab") {
            GroupMenu.run("Delete tab", group, window) { try store.deleteTab(tab, in: group) }
        })
        return menu
    }

    /// Asks for the tab's new name; a double-click on a tab runs this too, as in QuickPane.
    static func rename(_ tab: PinnedTab, in group: PinnedGroup, window: NSWindow?) {
        guard let name = TextPrompt.ask("Rename tab", initial: tab.name) else { return }
        GroupMenu.run("Rename tab", group, window) { try GroupStore.shared.renameTab(tab, in: group, to: name) }
    }
}
