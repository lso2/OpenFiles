// GroupStoreMoves.swift
// The pane's moves: pins, tabs, and groups up and down, dropped at a position, merged, or made into a new group.
// Exists to apply QuickPane's reorder and move commands to the Groups folder through GroupFolderMoves and rescan after.
// Defines: GroupStore move methods (extension)
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupStoreMoves.swift.md
import Foundation

extension GroupStore {
    /// Moves a pin one place up (-1) or down (+1) in its tab, as QuickPane's MovePin does.
    func movePin(_ pin: PinnedFolder, in tab: PinnedTab, by delta: Int) throws {
        guard let index = tab.pins.firstIndex(where: { $0.linkURL == pin.linkURL }),
              tab.pins.indices.contains(index + delta) else { return }
        defer { rescan() }
        try GroupFolderMoves.place(pin.linkURL, name: pin.displayName, in: tab.folder, at: index + delta, kind: .pin)
    }

    /// Puts a pin at `index` in `tab`, moving it from its own tab first when they differ.
    func placePin(_ pin: PinnedFolder, into tab: PinnedTab, at index: Int) throws {
        defer { rescan() }
        try GroupFolderMoves.place(pin.linkURL, name: pin.displayName, in: tab.folder, at: index, kind: .pin)
    }

    /// Moves a pin to the end of a group's active tab, as QuickPane's MovePinToGroup does.
    func movePin(_ pin: PinnedFolder, toGroup group: PinnedGroup) throws {
        let index = activeTabIndex(of: group)
        guard group.tabs.indices.contains(index) else { return }
        try placePin(pin, into: group.tabs[index], at: Int.max)
    }

    /// Moves a group one place up (-1) or down (+1), as QuickPane's MoveGroup does.
    func moveGroup(_ group: PinnedGroup, by delta: Int) throws {
        guard let index = groups.firstIndex(where: { $0.folder == group.folder }),
              groups.indices.contains(index + delta) else { return }
        try placeGroup(group, at: index + delta)
    }

    /// Puts a group at `index` among the groups and renumbers them, keeping each group's open state and active tab.
    func placeGroup(_ group: PinnedGroup, at index: Int) throws {
        defer { rescan() }
        let placement = try GroupFolderMoves.place(
            group.folder, name: group.name, in: AppPaths.groupsFolder, at: index, kind: .folder)
        UiStateStore.shared.moveGroupKeys(placement.renames)
    }

    /// Moves every tab of `source` into `dest`, as QuickPane's MergeGroups does when a group is dropped on another.
    func mergeGroup(_ source: PinnedGroup, into dest: PinnedGroup) throws {
        guard source.folder != dest.folder else { return }
        defer { rescan() }
        try GroupFolderMoves.merge(group: source.folder, into: dest.folder, destTabName: dest.tabs.first?.name ?? dest.name)
    }

    /// Moves a tab one place left (-1) or right (+1), as QuickPane's MoveTab does.
    func moveTab(_ tab: PinnedTab, in group: PinnedGroup, by delta: Int) throws {
        guard let index = group.tabs.firstIndex(where: { $0.folder == tab.folder }),
              group.tabs.indices.contains(index + delta) else { return }
        try placeTab(tab, from: group, into: group, at: index + delta)
    }

    /// Puts a tab at `index` in `dest`, moving it out of `source` first when the groups differ.
    /// The placed tab becomes the active tab of `dest`. A source group left with nothing in it is deleted through `removeEmptied`.
    func placeTab(_ tab: PinnedTab, from source: PinnedGroup, into dest: PinnedGroup, at index: Int) throws {
        // The one tab of a group with no tab folders is the group folder itself, with no tab folder to move.
        guard tab.folder.path != source.folder.path else { return }
        defer { rescan() }
        if source.folder != dest.folder {
            try GroupFolderMoves.materializeTab(of: dest.folder, name: dest.tabs.first?.name ?? dest.name)
        }
        let placement = try GroupFolderMoves.place(tab.folder, name: tab.name, in: dest.folder, at: index, kind: .folder)
        let tabs = GroupFolderMoves.entries(in: dest.folder, kind: .folder)
        if let position = tabs.firstIndex(where: { $0.url.path == placement.final.path }) {
            UiStateStore.shared.setInteger("tab:" + dest.folder.path, position)
        }
        if source.folder != dest.folder, GroupFolderMoves.isEmptyGroup(source.folder) {
            try GroupFolderEdits.removeEmptied(source.folder)
        }
    }

    /// Makes a tab its own group after the last group, as QuickPane's MoveTabToNewGroup does.
    /// A source group left with nothing in it is deleted through `GroupFolderEdits.removeEmptied`.
    func moveTabToNewGroup(_ tab: PinnedTab, from group: PinnedGroup) throws {
        guard tab.folder.path != group.folder.path else { return }
        defer { rescan() }
        _ = try GroupFolderMoves.makeGroup(fromTab: tab.folder, name: tab.name, root: AppPaths.groupsFolder)
        if GroupFolderMoves.isEmptyGroup(group.folder) {
            try GroupFolderEdits.removeEmptied(group.folder)
        }
    }
}
