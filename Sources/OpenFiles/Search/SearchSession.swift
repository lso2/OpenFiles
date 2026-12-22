// SearchSession.swift
// One running search: Spotlight and the folder crawl together, merged without repeats, filtered, and sent in batches.
// Exists to send the window results while they are found and to end the whole search with one call.
// Defines: SearchLocation, SearchResultRules, SearchSession
// Notes: docs/notes/app/Sources/OpenFiles/Search/SearchSession.swift.md
import Foundation

/// The Search tab's Location choices.
nonisolated enum SearchLocation: Sendable {
    case thisMac, currentFolder, allSubfolders
}

/// The checks every result passes, whichever search found it.
nonisolated struct SearchResultRules: Sendable {
    let query: SearchQuery
    let folder: URL
    let location: SearchLocation
    let includeHidden: Bool
    let now: Date

    // Both paths are standardized: /private/tmp becomes /tmp, as in the paths a folder crawl reports.
    func accepts(_ item: FileItem) -> Bool {
        if location == .currentFolder
            && item.url.deletingLastPathComponent().standardizedFileURL.path != folder.standardizedFileURL.path {
            return false
        }
        if !includeHidden && (item.isHidden || item.url.pathComponents.contains { $0.hasPrefix(".") && $0 != "." }) {
            return false
        }
        return query.filtersMatch(item, now: now)
    }
}

final class SearchSession {
    let rules: SearchResultRules
    /// Called with every result so far, at most every 300 ms while the search runs, and once more when it finishes.
    var onUpdate: (([FileItem], Bool) -> Void)?
    private(set) var results: [FileItem] = []
    private(set) var isFinished = false
    private let contents: Bool
    private var seen: Set<String> = []
    private var spotlight: SpotlightSearch?
    private var spotlightBuild: Task<Void, Never>?
    private var crawl: Task<Void, Never>?
    private var spotlightDone = false
    private var crawlDone = false
    private var updateScheduled = false
    private var sentFirstUpdate = false

    init(_ rules: SearchResultRules, contents: Bool) {
        self.rules = rules
        self.contents = contents
    }

    func start() {
        let scope: URL? = rules.location == .thisMac ? nil : rules.folder
        spotlight = SpotlightSearch(rules.query, scope: scope, contents: contents,
                                    includeHidden: rules.includeHidden) { [weak self] paths, finished in
            self?.receive(paths, finished: finished)
        }
        if let spotlight, !spotlight.start() {
            Log.info("NSMetadataQuery.start returned false for \(rules.folder.path)")
            spotlightDone = true
        }
        if spotlight == nil { spotlightDone = true }

        if rules.location == .thisMac {
            crawlDone = true
        } else {
            let rules = self.rules
            // The crawl has a reference to the session until it returns. After cancel(), it returns within one item.
            crawl = Task.detached(priority: .userInitiated) { [self] in
                await FolderCrawlSearch.run(rules.query, in: rules.folder, recursive: rules.location == .allSubfolders,
                                            includeHidden: rules.includeHidden, now: rules.now) { items in
                    await self.add(items)
                }
                await self.crawlFinished()
            }
        }
        finishIfDone()
    }

    func cancel() {
        onUpdate = nil
        spotlight?.stop()
        crawl?.cancel()
        spotlightBuild?.cancel()
    }

    // Batches of Spotlight paths are turned into items off the main thread in order, with the finished call after the last batch.
    private func receive(_ paths: [String], finished: Bool) {
        let previous = spotlightBuild
        let rules = self.rules
        spotlightBuild = Task { [weak self] in
            await previous?.value
            let items = await Task.detached(priority: .userInitiated) {
                var typeTexts = TypeTextCache()
                return paths.map { DirectoryLoader.item(URL(fileURLWithPath: $0), typeTexts: &typeTexts) }.filter(rules.accepts)
            }.value
            guard let self, !Task.isCancelled else { return }
            self.add(items)
            if finished {
                self.spotlightDone = true
                self.finishIfDone()
            }
        }
    }

    private func crawlFinished() {
        crawlDone = true
        finishIfDone()
    }

    // The crawl and Spotlight can both find an item; the path with its parent folder resolved identifies it.
    private func add(_ items: [FileItem]) {
        var added = false
        for item in items where seen.insert(FileOperationEngine.resolvedParent(item.url).path).inserted {
            results.append(item)
            added = true
        }
        if added { scheduleUpdate() }
    }

    private func scheduleUpdate() {
        guard !updateScheduled, !isFinished else { return }
        updateScheduled = true
        let wait: Duration = sentFirstUpdate ? .milliseconds(300) : .zero
        Task { [weak self] in
            try? await Task.sleep(for: wait)
            guard let self, self.updateScheduled else { return }
            self.updateScheduled = false
            self.sentFirstUpdate = true
            self.onUpdate?(self.results, false)
        }
    }

    private func finishIfDone() {
        guard spotlightDone && crawlDone && !isFinished else { return }
        isFinished = true
        updateScheduled = false
        onUpdate?(results, true)
    }
}
