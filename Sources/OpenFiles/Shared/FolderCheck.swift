// FolderCheck.swift
// Whether a path is a folder to show in a window: a directory, with symlinks followed and packages excluded.
// Exists to count symlinks to folders, such as /tmp, /var, and /etc, as folders for typed paths.
// Defines: FolderCheck
// Notes: docs/notes/app/Sources/OpenFiles/Shared/FolderCheck.swift.md
import Foundation

nonisolated enum FolderCheck {
    /// True when `url`, or the item its symlinks point to, is a directory and not a package.
    static func isFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return false
        }
        let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isPackageKey])
        return values?.isPackage != true
    }
}
