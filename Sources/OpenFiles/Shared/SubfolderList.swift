// SubfolderList.swift
// Lists the visible subfolders of a folder, sorted the way Explorer sorts names.
// Exists to list subfolders one way for the breadcrumb menus and the pane's folder trees.
// Defines: SubfolderList
// Notes: docs/notes/app/Sources/OpenFiles/Shared/SubfolderList.swift.md
import Foundation

nonisolated enum SubfolderList {
    /// Throws the NSError from the directory read. Packages such as .app bundles are left out.
    static func folders(in folder: URL) throws -> [URL] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey]
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])
        return urls
            .filter { url in
                let values = try? url.resourceValues(forKeys: keys)
                return values?.isDirectory == true && values?.isPackage != true
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
