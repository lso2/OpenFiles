// GroupFolderEdits.swift
// Renames, repoints, removes, and trashes the folders and alias files under the Groups folder.
// Exists to give each QuickPane edit one disk-level call that works on any folder, the Groups folder or a test's.
// Defines: GroupFolderEdits
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupFolderEdits.swift.md
import Foundation

nonisolated enum GroupFolderEdits {
    /// A typed name as stored on disk: "/" is stored as ":", the character Finder shows as "/", and outer spaces are trimmed.
    static func cleanName(_ name: String) -> String {
        name.replacingOccurrences(of: "/", with: ":").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Group or tab folder name for an order. An item read with no order prefix is written with none.
    static func folderName(order: Int, name: String) -> String {
        order == Int.max ? name : NamePrefix.folderName(order: order, name: name)
    }

    /// Pin alias file name for an order. A pin read with no order prefix is written with none.
    static func pinName(order: Int, name: String) -> String {
        order == Int.max ? name : NamePrefix.pinName(order: order, name: name)
    }

    /// Renames a group or tab folder, keeping its order prefix. Returns the folder's new URL.
    static func renameFolder(_ folder: URL, order: Int, to name: String) throws -> URL {
        let target = folder.deletingLastPathComponent().appending(component: folderName(order: order, name: name))
        try move(folder, to: target)
        return target
    }

    /// Renames a pin's alias file, keeping its order prefix. Returns the alias file's new URL.
    static func renamePin(_ link: URL, order: Int, to name: String) throws -> URL {
        let target = link.deletingLastPathComponent().appending(component: pinName(order: order, name: name))
        try move(link, to: target)
        return target
    }

    /// Writes the pin's alias file again with a new target, keeping its name and place.
    /// The new alias is written beside it first. A target that cannot be bookmarked throws there, before the pin is changed.
    static func repointPin(_ link: URL, to target: URL) throws {
        let fresh = link.deletingLastPathComponent().appending(component: OrderedRename.tempPrefix + UUID().uuidString)
        try AliasFile.create(at: fresh, pointingTo: target)
        do {
            _ = try FileManager.default.replaceItemAt(link, withItemAt: fresh)
        } catch {
            try? FileManager.default.removeItem(at: fresh)
            throw error
        }
    }

    /// Deletes a pin's alias file. The item the pin points to is untouched.
    static func removePin(_ link: URL) throws {
        try FileManager.default.removeItem(at: link)
    }

    /// Moves a group or tab folder, with the alias files in it, to the Trash. Returns its URL in the Trash.
    @discardableResult
    static func trash(_ folder: URL) throws -> URL? {
        var trashed: NSURL?
        try FileManager.default.trashItem(at: folder, resultingItemURL: &trashed)
        return trashed as URL?
    }

    /// Deletes a group folder that a merge or a tab move emptied, as QuickPane's MergeGroups deletes it.
    /// A folder with anything besides Finder's .DS_Store in it is moved to the Trash. Returns its URL in the Trash, or nil.
    @discardableResult
    static func removeEmptied(_ folder: URL) throws -> URL? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path),
              names.allSatisfy({ $0 == ".DS_Store" }) else { return try trash(folder) }
        try FileManager.default.removeItem(at: folder)
        return nil
    }

    /// A rename that changes only letter case is a plain move too.
    private static func move(_ item: URL, to target: URL) throws {
        guard item.path != target.path else { return }
        try FileManager.default.moveItem(at: item, to: target)
    }
}
