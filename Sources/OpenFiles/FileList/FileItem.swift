// FileItem.swift
// One row of the details list: a file system entry with the values its columns show.
// Exists as the plain value type for loading and sorting folders off the main thread.
// Defines: FileItem
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileItem.swift.md
import Foundation

nonisolated struct FileItem: Sendable, Hashable {
    let url: URL
    let name: String
    /// A directory that is not a package. Packages such as .app bundles act as files.
    let isFolder: Bool
    let isPackage: Bool
    /// A Finder alias or a symbolic link.
    let isAlias: Bool
    let isHidden: Bool
    let modified: Date?
    /// Byte count for files; nil for folders and packages.
    let size: Int64?
    let typeIdentifier: String?
    /// Type column text.
    let kind: String
}
