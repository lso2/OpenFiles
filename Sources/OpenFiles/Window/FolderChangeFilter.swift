// FolderChangeFilter.swift
// Decides whether an FSEvents path changes what the open folder's list shows.
// Exists to reload the list for changes to its entries and their subfolders, and not for changes deeper in the tree.
// Defines: FolderChangeFilter
// Notes: docs/notes/app/Sources/OpenFiles/Window/FolderChangeFilter.swift.md
import Darwin
import Foundation

nonisolated enum FolderChangeFilter {
    /// True for the folder itself, its entries, and the entries of its subfolders (their dates change).
    static func affectsListing(_ eventPath: String, folder: URL) -> Bool {
        let event = normalized(eventPath)
        let base = normalized(realPath(folder.path))
        if event == base { return true }
        let prefix = base == "/" ? "/" : base + "/"
        guard event.hasPrefix(prefix) else { return false }
        return event.dropFirst(prefix.count).split(separator: "/").count <= 2
    }

    // FSEvents can report paths on the Data volume with its mount prefix.
    private static func normalized(_ path: String) -> String {
        var result = path
        let dataVolume = "/System/Volumes/Data"
        if result.hasPrefix(dataVolume + "/") { result = String(result.dropFirst(dataVolume.count)) }
        if result.count > 1 && result.hasSuffix("/") { result.removeLast() }
        return result
    }

    /// realpath(3) keeps the /private prefix that FSEvents reports, as in /private/tmp. Returns `path` when it fails.
    private static func realPath(_ path: String) -> String {
        guard let resolved = realpath(path, nil) else { return path }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
