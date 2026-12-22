// RenameRules.swift
// Turns the text typed into the rename field into the item's full new name, and finds an extension change.
// Exists to define Explorer's rename rules apart from any window, for tests that run without one.
// Defines: RenameRules
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/RenameRules.swift.md
import Foundation

nonisolated enum RenameRules {
    enum Outcome: Equatable {
        case unchanged
        case invalid(String)
        case rename(String)
    }

    /// With extensions hidden, the field holds the name without its extension, and the old extension is kept.
    /// An emptied field leaves the name as it was, as in Explorer.
    static func newName(typed: String, oldName: String, isFolder: Bool, extensionsShown: Bool) -> Outcome {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .unchanged }
        let keptExtension = isFolder || extensionsShown ? "" : UniqueName.split(oldName, hasExtension: true).ext
        let full = trimmed + keptExtension
        if full == oldName { return .unchanged }
        if full.contains("/") { return .invalid("A file name can't contain \"/\".") }
        if full == "." || full == ".." { return .invalid("A file name can't be \".\" or \"..\".") }
        return .rename(full)
    }

    /// The old and new extensions of a file whose extension changes, ignoring letter case. Nil for folders.
    static func extensionChange(from oldName: String, to newName: String, isFolder: Bool) -> (old: String, new: String)? {
        guard !isFolder else { return nil }
        let old = UniqueName.split(oldName, hasExtension: true).ext
        let new = UniqueName.split(newName, hasExtension: true).ext
        return old.lowercased() == new.lowercased() ? nil : (old, new)
    }

    /// The text placed in the rename field and the length selected in it: the name without its extension.
    static func editingText(for name: String, isFolder: Bool, extensionsShown: Bool) -> (text: String, selectedLength: Int) {
        let base = UniqueName.split(name, hasExtension: !isFolder).base
        let text = isFolder || extensionsShown ? name : base
        return (text, (base as NSString).length)
    }
}
