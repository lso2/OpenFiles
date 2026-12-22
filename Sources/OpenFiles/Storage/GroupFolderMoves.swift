// GroupFolderMoves.swift
// Puts a group, tab, or pin at a position among its siblings, moving it into another folder first when asked.
// Exists to port QuickPane's ReorderGroups, ReorderTabs, ReorderPins, MovePinToTab, MoveTabToGroup, and MergeGroups.
// Defines: GroupFolderMoves
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupFolderMoves.swift.md
import Foundation

nonisolated enum GroupFolderMoves {
    /// Group and tab folders are `.folder` entries; pins are `.pin` entries (alias files).
    enum Kind: Sendable { case folder, pin }

    /// Result of `place`: the item's final URL and every rename made, including the renumbered siblings.
    struct Placement: Sendable {
        let final: URL
        let renames: [(from: URL, to: URL)]
    }

    /// The entries of one kind in `parent`, ordered by prefix and then by name, as GroupScanner orders them.
    /// Each URL is `parent` plus the entry's name, in the same spelling as `parent` (a /tmp parent gives /tmp URLs).
    static func entries(in parent: URL, kind: Kind) -> [(url: URL, order: Int, name: String)] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isAliasFileKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: parent, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        var found: [(url: URL, order: Int, name: String)] = []
        for url in urls {
            let values = try? url.resourceValues(forKeys: Set(keys))
            let matches = kind == .folder ? values?.isDirectory == true : values?.isAliasFile == true
            guard matches else { continue }
            let (order, name) = NamePrefix.split(url.lastPathComponent)
            found.append((parent.appending(component: url.lastPathComponent), order, name))
        }
        return found.sorted { ($0.order, $0.name) < ($1.order, $1.name) }
    }

    /// True when two URLs name one location, also when one is spelled through a symlink such as /tmp.
    static func sameLocation(_ a: URL, _ b: URL) -> Bool {
        a.resolvingSymlinksInPath().path == b.resolvingSymlinksInPath().path
    }

    /// The order after the highest prefix among the entries of one kind in `parent`.
    static func nextOrder(in parent: URL, kind: Kind) -> Int {
        (entries(in: parent, kind: kind).map(\.order).filter { $0 != Int.max }.max() ?? 0) + 1
    }

    /// Puts `item` at `index` among the entries of `parent` and renumbers them all from 1.
    /// An item from another folder is moved into `parent` first. `name` is the item's name without its prefix.
    @discardableResult
    static func place(_ item: URL, name: String, in parent: URL, at index: Int, kind: Kind) throws -> Placement {
        var current = parent.appending(component: item.lastPathComponent)
        if !sameLocation(item.deletingLastPathComponent(), parent) {
            current = parent.appending(component: OrderedRename.tempPrefix + UUID().uuidString)
            try FileManager.default.moveItem(at: item, to: current)
        }
        var ordered = entries(in: parent, kind: kind).filter { $0.url.path != current.path }.map { (url: $0.url, name: $0.name) }
        ordered.insert((url: current, name: name), at: min(max(index, 0), ordered.count))
        var plan: [(from: URL, to: URL)] = []
        var final = current
        for (position, entry) in ordered.enumerated() {
            let leaf = kind == .folder
                ? NamePrefix.folderName(order: position + 1, name: entry.name)
                : NamePrefix.pinName(order: position + 1, name: entry.name)
            let target = parent.appending(component: leaf)
            plan.append((entry.url, target))
            if entry.url.path == current.path { final = target }
        }
        try OrderedRename.apply(plan)
        // The moved item is reported under the URL it had before the move.
        let renames = plan.filter { $0.from.path != $0.to.path }.map { $0.from.path == current.path ? (item, $0.to) : $0 }
        return Placement(final: final, renames: renames)
    }

    /// Gives a group with no tab folders its first tab folder and moves the group's alias files into it,
    /// as QuickPane does before writing into an implicit tab. Returns the new tab folder, or nil when the group has tab folders.
    @discardableResult
    static func materializeTab(of group: URL, name: String) throws -> URL? {
        guard entries(in: group, kind: .folder).isEmpty else { return nil }
        let tab = group.appending(component: NamePrefix.folderName(order: 1, name: name.isEmpty ? "Main" : name))
        try FileManager.default.createDirectory(at: tab, withIntermediateDirectories: false)
        for pin in entries(in: group, kind: .pin) {
            try FileManager.default.moveItem(at: pin.url, to: tab.appending(component: pin.url.lastPathComponent))
        }
        return tab
    }

    /// Moves a tab folder out into a new group after the last group, named after the tab. Returns the new group folder.
    static func makeGroup(fromTab tab: URL, name: String, root: URL) throws -> URL {
        let group = root.appending(component: NamePrefix.folderName(order: nextOrder(in: root, kind: .folder), name: name))
        try FileManager.default.createDirectory(at: group, withIntermediateDirectories: false)
        try FileManager.default.moveItem(at: tab, to: group.appending(component: NamePrefix.folderName(order: 1, name: name)))
        return group
    }

    /// Moves every tab of `source` to the end of `dest`, then deletes the emptied `source` folder through `removeEmptied`.
    /// A source with no tab folders is moved into `dest` whole, as one tab with its pins.
    /// Returns the source folder's URL in the Trash when other files were in it, or nil.
    @discardableResult
    static func merge(group source: URL, into dest: URL, destTabName: String) throws -> URL? {
        try materializeTab(of: dest, name: destTabName)
        let tabs = entries(in: source, kind: .folder)
        guard !tabs.isEmpty else {
            try place(source, name: NamePrefix.split(source.lastPathComponent).name, in: dest, at: Int.max, kind: .folder)
            return nil
        }
        for tab in tabs {
            try place(tab.url, name: tab.name, in: dest, at: Int.max, kind: .folder)
        }
        return try GroupFolderEdits.removeEmptied(source)
    }

    /// True when a group folder has no tab folders and no pins.
    static func isEmptyGroup(_ group: URL) -> Bool {
        entries(in: group, kind: .folder).isEmpty && entries(in: group, kind: .pin).isEmpty
    }
}
