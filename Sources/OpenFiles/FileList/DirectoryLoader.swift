// DirectoryLoader.swift
// Reads one folder's entries, or single search results, with the resource values the details list shows.
// Exists to list a folder off the main thread, with all values fetched in one pass.
// Defines: DirectoryLoader
// Notes: docs/notes/app/Sources/OpenFiles/FileList/DirectoryLoader.swift.md
import Foundation
import UniformTypeIdentifiers

nonisolated enum DirectoryLoader {
    /// Prefetched with the listing. The Type text is read through TypeTextCache, once per kind of file.
    static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isAliasFileKey, .isHiddenKey,
        .contentModificationDateKey, .fileSizeKey, .contentTypeKey, .isExecutableKey,
    ]
    private static let keySet = Set(keys)

    /// Throws the NSError from the directory read, such as a missing folder or denied access.
    static func load(_ folder: URL) throws -> [FileItem] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [])
        var typeTexts = TypeTextCache()
        return urls.map { item($0, typeTexts: &typeTexts) }
    }

    /// The row values of one entry, with a Type text read for it alone.
    static func item(_ url: URL) -> FileItem {
        var typeTexts = TypeTextCache()
        return item(url, typeTexts: &typeTexts)
    }

    /// The row values of the entry at `url`; values the file system does not return are left empty.
    static func item(_ url: URL, typeTexts: inout TypeTextCache) -> FileItem {
        let values = try? url.resourceValues(forKeys: keySet)
        let isDirectory = values?.isDirectory ?? false
        let isPackage = values?.isPackage ?? false
        let isFolder = isDirectory && !isPackage
        return FileItem(
            url: url,
            name: url.lastPathComponent,
            isFolder: isFolder,
            isPackage: isPackage,
            isAlias: values?.isAliasFile ?? false,
            isHidden: values?.isHidden ?? false,
            modified: values?.contentModificationDate,
            size: isDirectory ? nil : values?.fileSize.map(Int64.init),
            typeIdentifier: values?.contentType?.identifier,
            kind: isFolder ? "File folder" : typeTexts.text(for: url, values: values))
    }
}
