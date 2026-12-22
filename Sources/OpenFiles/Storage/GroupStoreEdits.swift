// GroupStoreEdits.swift
// The pane's edits to groups, tabs, and pins: rename, repoint, remove, delete, and a new group below another.
// Exists to apply each QuickPane menu edit to the Groups folder through GroupFolderEdits and rescan when it is done.
// Defines: GroupStore edit methods (extension)
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupStoreEdits.swift.md
import Foundation

extension GroupStore {
    /// Renames a pin's alias file, keeping its place, as QuickPane's RenamePin does.
    func renamePin(_ pin: PinnedFolder, to name: String) throws {
        let clean = GroupFolderEdits.cleanName(name)
        guard !clean.isEmpty, clean != pin.displayName else { return }
        defer { rescan() }
        _ = try GroupFolderEdits.renamePin(pin.linkURL, order: pin.order, to: clean)
    }

    /// Points a pin at a typed path, keeping its name and place, as QuickPane's Edit path does.
    func repointPin(_ pin: PinnedFolder, to path: String) throws {
        let typed = path.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        guard !typed.isEmpty else { return }
        defer { rescan() }
        try GroupFolderEdits.repointPin(pin.linkURL, to: URL(fileURLWithPath: (typed as NSString).expandingTildeInPath))
    }

    /// Deletes the pin's alias file, as QuickPane's RemovePin does. The pinned item is untouched.
    func removePin(_ pin: PinnedFolder) throws {
        defer { rescan() }
        try GroupFolderEdits.removePin(pin.linkURL)
    }

    /// A one-tab group renames its tab and its folder, as QuickPane's RenameGroup does; a group with tabs renames its folder.
    func renameGroup(_ group: PinnedGroup, to name: String) throws {
        let clean = GroupFolderEdits.cleanName(name)
        guard !clean.isEmpty else { return }
        defer { rescan() }
        if group.tabs.count == 1, let tab = group.tabs.first, tab.folder.path != group.folder.path, tab.name != clean {
            _ = try GroupFolderEdits.renameFolder(tab.folder, order: tab.order, to: clean)
        }
        guard clean != group.name else { return }
        let renamed = try GroupFolderEdits.renameFolder(group.folder, order: group.order, to: clean)
        UiStateStore.shared.moveGroupKeys([(group.folder, renamed)])
    }

    /// Renames a tab folder, keeping its place. The one tab of a group with no tab folders is the group itself.
    func renameTab(_ tab: PinnedTab, in group: PinnedGroup, to name: String) throws {
        if tab.folder.path == group.folder.path {
            try renameGroup(group, to: name)
            return
        }
        let clean = GroupFolderEdits.cleanName(name)
        guard !clean.isEmpty, clean != tab.name else { return }
        defer { rescan() }
        _ = try GroupFolderEdits.renameFolder(tab.folder, order: tab.order, to: clean)
    }

    /// Moves the group folder and its pins to the Trash, as QuickPane's DeleteGroup sends it to the Recycle Bin.
    func deleteGroup(_ group: PinnedGroup) throws {
        defer { rescan() }
        try GroupFolderEdits.trash(group.folder)
    }

    /// Moves the tab folder to the Trash. Deleting the last tab of a group deletes the group, as in QuickPane.
    func deleteTab(_ tab: PinnedTab, in group: PinnedGroup) throws {
        if group.tabs.count <= 1 || tab.folder.path == group.folder.path {
            try deleteGroup(group)
            return
        }
        defer { rescan() }
        try GroupFolderEdits.trash(tab.folder)
    }

    /// Adds a group and places it right after `reference`, as QuickPane's CreateGroupAfter does.
    func createGroup(named name: String, after reference: PinnedGroup) throws {
        let created = try createGroup(named: name)
        defer { rescan() }
        let position = (groups.firstIndex { $0.folder.path == reference.folder.path } ?? groups.count - 1) + 1
        let placement = try GroupFolderMoves.place(
            created.folder, name: created.name, in: AppPaths.groupsFolder, at: position, kind: .folder)
        UiStateStore.shared.moveGroupKeys(placement.renames)
    }
}
