// PinMenu.swift
// The pin items of a pin row's right-click menu: Rename, Edit Path, Move to Group, Move Up, Move Down, and Remove.
// Exists to reproduce GroupSection.xaml.cs BuildPinMenu, with the spec's Remove from QuickPane for Remove Shortcut.
// Defines: PinMenu
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/PinMenu.swift.md
import AppKit

enum PinMenu {
    /// Adds the pin items after the row's Open items. The menu must have `autoenablesItems` off.
    static func addItems(to menu: NSMenu, place: PinPlace, window: NSWindow?) {
        let store = GroupStore.shared
        let pin = place.pin
        menu.addItem(ClosureMenuItem.make("Rename…") {
            guard let name = TextPrompt.ask("Rename pin", initial: pin.displayName) else { return }
            run("Rename pin", pin, window) { try store.renamePin(pin, to: name) }
        })
        menu.addItem(ClosureMenuItem.make("Edit Path…") {
            guard let path = TextPrompt.ask("Edit path", initial: pin.target?.path ?? "") else { return }
            run("Edit path", pin, window) { try store.repointPin(pin, to: path) }
        })
        menu.addItem(.separator())

        let moveTo = NSMenuItem(title: "Move to Group", action: nil, keyEquivalent: "")
        let groups = NSMenu()
        for group in store.groups where group.folder != place.group.folder {
            groups.addItem(ClosureMenuItem.make(group.name) {
                run("Move to group", pin, window) { try store.movePin(pin, toGroup: group) }
            })
        }
        moveTo.submenu = groups
        moveTo.isEnabled = !groups.items.isEmpty
        menu.addItem(moveTo)

        let index = place.tab.pins.firstIndex { $0.linkURL == pin.linkURL } ?? 0
        let up = ClosureMenuItem.make("Move Up") {
            run("Move up", pin, window) { try store.movePin(pin, in: place.tab, by: -1) }
        }
        up.isEnabled = index > 0
        menu.addItem(up)
        let down = ClosureMenuItem.make("Move Down") {
            run("Move down", pin, window) { try store.movePin(pin, in: place.tab, by: 1) }
        }
        down.isEnabled = index < place.tab.pins.count - 1
        menu.addItem(down)
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("Remove from QuickPane") {
            run("Remove from QuickPane", pin, window) { try store.removePin(pin) }
        })
    }

    /// Runs one edit and shows the alias file path and the NSError when it throws.
    private static func run(_ operation: String, _ pin: PinnedFolder, _ window: NSWindow?, _ edit: () throws -> Void) {
        do {
            try edit()
        } catch {
            ErrorAlert.show(operation: operation, path: pin.linkURL.path, error: error, window: window)
        }
    }
}
