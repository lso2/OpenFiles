// SpotlightSearch.swift
// One Spotlight query for a search: names, and contents when that option is on, within a folder or the whole Mac.
// Exists to query Spotlight's index for names and, with File contents on, for text inside documents.
// Defines: SpotlightSearch
// Notes: docs/notes/app/Sources/OpenFiles/Search/SpotlightSearch.swift.md
import Foundation

final class SpotlightSearch {
    private let query = NSMetadataQuery()
    private var observers: [NSObjectProtocol] = []
    private var delivered = 0
    private var finished = false
    private let onPaths: ([String], Bool) -> Void

    /// `scope` nil searches the whole Mac. `onPaths` receives paths found since its last call, and true once
    /// Spotlight has gathered everything. Returns nil for a query with nothing to search for.
    init?(_ search: SearchQuery, scope: URL?, contents: Bool, includeHidden: Bool,
          onPaths: @escaping ([String], Bool) -> Void) {
        guard let predicate = Self.predicate(for: search, contents: contents, includeHidden: includeHidden) else { return nil }
        self.onPaths = onPaths
        query.predicate = predicate
        query.searchScopes = scope.map { [$0] } ?? [NSMetadataQueryLocalComputerScope]
        query.notificationBatchingInterval = 0.25
        let center = NotificationCenter.default
        for (name, done) in [(Notification.Name.NSMetadataQueryGatheringProgress, false),
                             (.NSMetadataQueryDidFinishGathering, true)] {
            observers.append(center.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.deliver(finished: done) }
            })
        }
    }

    /// Returns NSMetadataQuery.start's answer; false means Spotlight did not run the query.
    func start() -> Bool {
        query.start()
    }

    func stop() {
        query.stop()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
    }

    // Progress calls read the results past the count already read. The final call reads every result again,
    // and SearchSession drops the repeats.
    private func deliver(finished done: Bool) {
        guard !finished else { return }
        query.disableUpdates()
        let count = query.resultCount
        let start = done ? 0 : delivered
        var paths: [String] = []
        if count > start {
            paths.reserveCapacity(count - start)
            for index in start..<count {
                let item = query.result(at: index) as? NSMetadataItem
                if let path = item?.value(forAttribute: NSMetadataItemPathKey) as? String { paths.append(path) }
            }
        }
        delivered = count
        query.enableUpdates()
        if done {
            finished = true
            stop()
        }
        onPaths(paths, done)
    }

    // MARK: Predicate

    /// With `includeHidden` false, items Spotlight marks as system files are left out, as Finder's searches leave
    /// them out; most of ~/Library and /System are marked so.
    static func predicate(for search: SearchQuery, contents: Bool, includeHidden: Bool) -> NSPredicate? {
        var parts: [NSPredicate] = []
        for term in search.terms {
            let name = NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, "*\(term)*")
            if contents {
                let text = NSPredicate(format: "%K CONTAINS[cd] %@", "kMDItemTextContent", term)
                parts.append(NSCompoundPredicate(orPredicateWithSubpredicates: [name, text]))
            } else {
                parts.append(name)
            }
        }
        if let kind = search.kind, let predicate = kindPredicate(kind) {
            parts.append(predicate)
        }
        if let size = search.size {
            let range = size.bytes
            parts.append(NSPredicate(format: "%K >= %lld", NSMetadataItemFSSizeKey, range.lower))
            if let upper = range.upper { parts.append(NSPredicate(format: "%K <= %lld", NSMetadataItemFSSizeKey, upper)) }
        }
        if let date = search.date, let interval = date.interval(around: Date()) {
            parts.append(NSPredicate(format: "%K >= %@ AND %K < %@",
                                     NSMetadataItemFSContentChangeDateKey, interval.start as NSDate,
                                     NSMetadataItemFSContentChangeDateKey, interval.end as NSDate))
        }
        if !includeHidden && !parts.isEmpty {
            parts.append(NSPredicate(format: "%K != %@", "kMDItemSupportFileType", "MDSystemFile"))
        }
        return combined(parts, and: true)
    }

    // NSMetadataQuery throws NSInvalidArgumentException for an AND or OR compound with a single subpredicate.
    private static func combined(_ parts: [NSPredicate], and: Bool) -> NSPredicate? {
        guard parts.count > 1 else { return parts.first }
        return and ? NSCompoundPredicate(andPredicateWithSubpredicates: parts)
            : NSCompoundPredicate(orPredicateWithSubpredicates: parts)
    }

    private static func kindPredicate(_ kind: SearchKind) -> NSPredicate? {
        let identifiers: [String] = switch kind {
        case .folder: ["public.folder"]
        case .link: ["com.apple.alias-file", "public.symlink"]
        default: kind.contentTypes.map(\.identifier)
        }
        // kMDItemContentTypeTree lists the type and every type it conforms to.
        let each = identifiers.map { NSPredicate(format: "%K == %@", NSMetadataItemContentTypeTreeKey, $0) }
        return combined(each, and: false)
    }
}
