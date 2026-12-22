// GroupMenu.swift
// Right-click menu of a group header: Rename Group, New Tab, New Group, Add Folder, Add File, Move Up, Move Down, Delete Group.
// Exists to reproduce GroupSection.xaml.cs BuildGroupMenu with the spec's names for the group commands.
// Defines: GroupMenu
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/GroupMenu.swift.md
import AppKit

enum GroupMenu {
    static func make(group: PinnedGroup, window: NSWindow?) -> NSMenu {
        let store = GroupStore.shared
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(ClosureMenuItem.make("Rename Group…") { rename(group, window: window) })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("New Tab…") {
            guard let name = TextPrompt.ask("New tab name") else { return }
            run("New tab", group, window) { try store.addTab(named: name, to: group) }
        })
        menu.addItem(ClosureMenuItem.make("New Group…") {
            guard let name = TextPrompt.ask("New group name") else { return }
            run("New group", group, window) { try store.createGroup(named: name, after: group) }
        })
        menu.addItem(ClosureMenuItem.make("Add Folder…") { add(to: group, folders: true, window: window) })
        menu.addItem(ClosureMenuItem.make("Add File…") { add(to: group, folders: false, window: window) })
        let index = store.groups.firstIndex { $0.folder == group.folder } ?? 0
        let up = ClosureMenuItem.make("Move Up") {
            run("Move up", group, window) { try store.moveGroup(group, by: -1) }
        }
        up.isEnabled = index > 0
        menu.addItem(up)
        let down = ClosureMenuItem.make("Move Down") {
            run("Move down", group, window) { try store.moveGroup(group, by: 1) }
        }
        down.isEnabled = index < store.groups.count - 1
        menu.addItem(down)
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("Delete Group…") { delete(group, window: window) })
        return menu
    }

    /// A one-tab group shows its tab name as its header, and that name is offered for editing.
    static func rename(_ group: PinnedGroup, window: NSWindow?) {
        let current = group.tabs.count == 1 ? (group.tabs.first?.name ?? group.name) : group.name
        guard let name = TextPrompt.ask("Rename group", initial: current) else { return }
        run("Rename group", group, window) { try GroupStore.shared.renameGroup(group, to: name) }
    }

    /// Asks first when the group has pins, as QuickPane's ConfirmDeleteGroup does.
    private static func delete(_ group: PinnedGroup, window: NSWindow?) {
        let count = group.tabs.reduce(0) { $0 + $1.pins.count }
        if count > 0 {
            let alert = NSAlert()
            alert.messageText = "Delete the group \"\(group.name)\" and its \(count) \(count == 1 ? "pin" : "pins")?"
            alert.informativeText = "The group folder will be moved to the Trash."
            alert.addButton(withTitle: "Delete")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        run("Delete group", group, window) { try GroupStore.shared.deleteGroup(group) }
    }

    /// Pins a chosen folder or file to the group's active tab, as QuickPane's Add folder and Add file items do.
    private static func add(to group: PinnedGroup, folders: Bool, window: NSWindow?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = folders
        panel.canChooseFiles = !folders
        panel.allowsMultipleSelection = true
        panel.prompt = "Pin"
        panel.message = folders ? "Choose folders to pin" : "Choose files to pin"
        guard panel.runModal() == .OK else { return }
        run(folders ? "Add folder" : "Add file", group, window) { try GroupStore.shared.addPins(panel.urls, to: group) }
    }

    /// Runs one change and shows the group folder path and the NSError when it throws.
    static func run(_ operation: String, _ group: PinnedGroup, _ window: NSWindow?, _ change: () throws -> Void) {
        do {
            try change()
        } catch {
            ErrorAlert.show(operation: operation, path: group.folder.path, error: error, window: window)
        }
    }
}
