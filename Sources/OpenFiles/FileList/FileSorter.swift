// FileSorter.swift
// Explorer's sort rules for the details list.
// Exists to sort folders and files as two blocks, by numeric, case-insensitive names, off the main thread.
// Defines: FileSortColumn, FileSortOrder, FileSorter
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileSorter.swift.md
import Foundation

nonisolated enum FileSortColumn: String, Sendable {
    /// `folder` is the search results column with each item's parent folder.
    case name, modified, type, size, folder
}

nonisolated struct FileSortOrder: Sendable, Equatable {
    var column: FileSortColumn = .name
    var ascending = true
}

nonisolated enum FileSorter {
    /// Ascending puts the folder block first and descending puts it last, as in Explorer.
    static func sorted(_ items: [FileItem], by order: FileSortOrder) -> [FileItem] {
        let folders = items.filter(\.isFolder).sorted { precedes($0, $1, order) }
        let files = items.filter { !$0.isFolder }.sorted { precedes($0, $1, order) }
        return order.ascending ? folders + files : files + folders
    }

    private static func precedes(_ a: FileItem, _ b: FileItem, _ order: FileSortOrder) -> Bool {
        var result = compare(a, b, by: order.column)
        if result == .orderedSame && order.column != .name {
            result = a.name.localizedStandardCompare(b.name)
        }
        return order.ascending ? result == .orderedAscending : result == .orderedDescending
    }

    private static func compare(_ a: FileItem, _ b: FileItem, by column: FileSortColumn) -> ComparisonResult {
        switch column {
        case .name: return a.name.localizedStandardCompare(b.name)
        case .type: return a.kind.localizedStandardCompare(b.kind)
        case .modified: return rank(a.modified ?? .distantPast, b.modified ?? .distantPast)
        case .size: return rank(a.size ?? -1, b.size ?? -1)
        case .folder:
            return a.url.deletingLastPathComponent().path.localizedStandardCompare(b.url.deletingLastPathComponent().path)
        }
    }

    private static func rank<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
        a < b ? .orderedAscending : (a > b ? .orderedDescending : .orderedSame)
    }
}
