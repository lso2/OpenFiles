// FolderCrawlSearch.swift
// Walks a folder, and its subfolders when asked, for items whose names match a search and pass its filters.
// Exists for places Spotlight does not index, such as excluded folders and unindexed volumes, which Explorer crawls too.
// Defines: FolderCrawlSearch
// Notes: docs/notes/app/Sources/OpenFiles/Search/FolderCrawlSearch.swift.md
import Foundation

nonisolated enum FolderCrawlSearch {
    /// Sends matches in batches of up to 200, or sooner when 250 ms have passed, and stops when its task is canceled.
    /// Hidden items, and everything inside hidden folders, are skipped unless `includeHidden` is true.
    static func run(_ query: SearchQuery, in folder: URL, recursive: Bool, includeHidden: Bool, now: Date,
                    send: @Sendable ([FileItem]) async -> Void) async {
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !recursive { options.insert(.skipsSubdirectoryDescendants) }
        if !includeHidden { options.insert(.skipsHiddenFiles) }
        // Unreadable subfolders are skipped, and the walk continues, as Explorer's does.
        guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: DirectoryLoader.keys,
                                                        options: options, errorHandler: { _, _ in true }) else { return }
        let clock = ContinuousClock()
        var batch: [FileItem] = []
        var lastSent = clock.now
        var typeTexts = TypeTextCache()
        while let url = walk.nextObject() as? URL {
            if Task.isCancelled { return }
            guard query.nameMatches(url.lastPathComponent) else { continue }
            let item = DirectoryLoader.item(url, typeTexts: &typeTexts)
            guard query.filtersMatch(item, now: now) else { continue }
            batch.append(item)
            if batch.count >= 200 || clock.now - lastSent > .milliseconds(250) {
                await send(batch)
                batch = []
                lastSent = clock.now
            }
        }
        if !batch.isEmpty && !Task.isCancelled { await send(batch) }
    }
}
