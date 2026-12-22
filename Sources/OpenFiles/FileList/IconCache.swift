// IconCache.swift
// Icons for files, folders, and pane rows, cached by file type or by path.
// Exists to fetch each type's icon once while a large folder is scrolled.
// Defines: IconCache
// Notes: docs/notes/app/Sources/OpenFiles/FileList/IconCache.swift.md
import AppKit
import UniformTypeIdentifiers

enum IconCache {
    private static var byType: [String: NSImage] = [:]
    private static var byPath: [String: NSImage] = [:]
    private static let maxPathEntries = 2000

    /// Plain files share one icon per type; folders, packages, and aliases can carry their own icon.
    static func icon(for item: FileItem) -> NSImage {
        if item.isFolder || item.isPackage || item.isAlias {
            return icon(forPath: item.url.path)
        }
        let key = item.typeIdentifier ?? UTType.data.identifier
        if let cached = byType[key] { return cached }
        let image = NSWorkspace.shared.icon(for: UTType(key) ?? .data)
        byType[key] = image
        return image
    }

    static func icon(forPath path: String) -> NSImage {
        if let cached = byPath[path] { return cached }
        if byPath.count >= maxPathEntries { byPath.removeAll() }
        let image = NSWorkspace.shared.icon(forFile: path)
        byPath[path] = image
        return image
    }

    /// A 16-point copy for a menu item, which draws an image at its own size; the cached icon keeps its size.
    static func menuIcon(forPath path: String) -> NSImage {
        let image = (icon(forPath: path).copy() as? NSImage) ?? NSImage()
        image.size = NSSize(width: 16, height: 16)
        return image
    }
}
