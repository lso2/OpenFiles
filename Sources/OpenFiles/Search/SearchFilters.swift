// SearchFilters.swift
// The Refine filters of Explorer's search: kind, size, and date modified, with the values each one matches.
// Exists to define one set of filter rules for the Search tab's menus, the query parser, Spotlight, and the folder crawl.
// Defines: SearchKind, SearchSize, SearchDate
// Notes: docs/notes/app/Sources/OpenFiles/Search/SearchFilters.swift.md
import Foundation
import UniformTypeIdentifiers

/// Explorer's kind:= values that have a Mac counterpart.
nonisolated enum SearchKind: String, CaseIterable, Sendable {
    case document, folder, link, movie, music, picture, program

    var title: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    /// Content types each kind covers; folder and link are read from the item's flags.
    var contentTypes: [UTType] {
        switch self {
        case .document: [.text, .compositeContent, UTType("com.microsoft.word.doc")].compactMap { $0 }
        case .movie: [.movie]
        case .music: [.audio]
        case .picture: [.image]
        case .program: [.application]
        case .folder, .link: []
        }
    }

    func matches(_ item: FileItem) -> Bool {
        switch self {
        case .folder: return item.isFolder
        case .link: return item.isAlias
        default:
            guard !item.isFolder, let identifier = item.typeIdentifier, let type = UTType(identifier) else { return false }
            return contentTypes.contains { type.conforms(to: $0) }
        }
    }
}

/// Explorer's size: buckets, in units of 1,024 bytes. Folders match none of them.
nonisolated enum SearchSize: String, CaseIterable, Sendable {
    case empty, tiny, small, medium, large, huge, gigantic

    private static let kb: Int64 = 1024
    private static let mb: Int64 = 1024 * 1024
    private static let gb: Int64 = 1024 * 1024 * 1024

    var title: String {
        switch self {
        case .empty: "Empty (0 KB)"
        case .tiny: "Tiny (0 to 16 KB)"
        case .small: "Small (16 KB to 1 MB)"
        case .medium: "Medium (1 to 128 MB)"
        case .large: "Large (128 MB to 1 GB)"
        case .huge: "Huge (1 to 4 GB)"
        case .gigantic: "Gigantic (over 4 GB)"
        }
    }

    /// Smallest and largest byte counts included; nil for no upper limit.
    var bytes: (lower: Int64, upper: Int64?) {
        switch self {
        case .empty: (0, 0)
        case .tiny: (1, 16 * Self.kb)
        case .small: (16 * Self.kb + 1, Self.mb)
        case .medium: (Self.mb + 1, 128 * Self.mb)
        case .large: (128 * Self.mb + 1, Self.gb)
        case .huge: (Self.gb + 1, 4 * Self.gb)
        case .gigantic: (4 * Self.gb + 1, nil)
        }
    }

    func matches(_ item: FileItem) -> Bool {
        guard let size = item.size else { return false }
        let range = bytes
        return size >= range.lower && (range.upper.map { size <= $0 } ?? true)
    }
}

/// Explorer's datemodified: values, as calendar periods around the moment the search runs.
nonisolated enum SearchDate: String, CaseIterable, Sendable {
    case today, yesterday
    case thisWeek = "this week", lastWeek = "last week"
    case thisMonth = "this month", lastMonth = "last month"
    case thisYear = "this year", lastYear = "last year"

    var title: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    func interval(around now: Date, calendar: Calendar = .current) -> DateInterval? {
        let (unit, back): (Calendar.Component, Int) = switch self {
        case .today: (.day, 0)
        case .yesterday: (.day, -1)
        case .thisWeek: (.weekOfYear, 0)
        case .lastWeek: (.weekOfYear, -1)
        case .thisMonth: (.month, 0)
        case .lastMonth: (.month, -1)
        case .thisYear: (.year, 0)
        case .lastYear: (.year, -1)
        }
        guard let day = calendar.date(byAdding: unit, value: back, to: now) else { return nil }
        return calendar.dateInterval(of: unit, for: day)
    }

    func matches(_ item: FileItem, now: Date) -> Bool {
        guard let modified = item.modified, let interval = interval(around: now) else { return false }
        return modified >= interval.start && modified < interval.end
    }
}
