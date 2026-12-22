// WindowTargets.swift
// Turns the items macOS hands the app to open into windows: one per folder, with files selected in their folder.
// Exists to split an open request into folders to show and items to select, for Show in Finder and for opened folders.
// Defines: WindowTarget, WindowTargets
// Notes: docs/notes/app/Sources/OpenFiles/App/WindowTargets.swift.md
import Foundation

nonisolated struct WindowTarget: Sendable {
    let folder: URL
    var selecting: [URL]
}

nonisolated enum WindowTargets {
    /// A folder opens as itself; a file or a package such as an .app bundle opens its parent folder with it selected.
    /// Items that share a folder share one window, and windows keep the order their folders first appear in.
    static func plan(_ urls: [URL]) -> [WindowTarget] {
        var targets: [WindowTarget] = []
        var indexByFolder: [String: Int] = [:]
        for url in urls {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            let isFolder = values?.isDirectory == true && values?.isPackage != true
            let folder = isFolder ? url : url.deletingLastPathComponent()
            let key = folder.standardizedFileURL.path
            if let index = indexByFolder[key] {
                if !isFolder { targets[index].selecting.append(url) }
            } else {
                indexByFolder[key] = targets.count
                targets.append(WindowTarget(folder: folder, selecting: isFolder ? [] : [url]))
            }
        }
        return targets
    }
}
