// FileOperationEngine.swift
// Runs one copy or move request: target names, conflicts, folder merges, and the folder-into-itself check.
// Exists to apply Explorer's copy and move rules in one place and return a report for undo.
// Defines: FileOperationEngine
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileOperationEngine.swift.md
import Darwin
import Foundation

nonisolated final class FileOperationEngine {
    typealias Resolver = @Sendable (ConflictQuestion) -> ConflictAnswer

    private enum Outcome { case arrived, partial, failed }

    private let request: FileOperationRequest
    private let progress: OperationProgress
    private let resolve: Resolver
    private var standingChoice: ConflictChoice?
    private var report = FileOperationReport()

    init(request: FileOperationRequest, progress: OperationProgress, resolve: @escaping Resolver) {
        self.request = request
        self.progress = progress
        self.resolve = resolve
    }

    /// Runs on a background thread chosen by the caller, which `resolve` may block.
    func run() -> FileOperationReport {
        let folder = request.destination.standardizedFileURL.resolvingSymlinksInPath()
        var planned: [(source: URL, method: TransferMethod)] = []
        for raw in request.sources {
            let source = Self.resolvedParent(raw)
            if Self.contains(source, folder) {
                report.failures.append(FileOperationFailure(
                    path: source.path, error: FileOperationError.destinationInsideSource()))
                continue
            }
            planned.append((source, FileTransfer.method(for: request.kind, source: source, destinationFolder: folder)))
        }
        for item in planned {
            let measured = item.method == .rename ? (files: 1, bytes: Int64(0)) : Self.measure(item.source)
            progress.addTotals(files: measured.files, bytes: measured.bytes)
        }
        for item in planned {
            if progress.isCancelled { break }
            place(item.source, into: folder, method: item.method)
            if item.method == .rename { progress.addDone(files: 1, bytes: 0) }
        }
        report.cancelled = progress.isCancelled
        return report
    }

    // MARK: Placing one item

    private func place(_ source: URL, into folder: URL, method: TransferMethod) {
        let name = source.lastPathComponent
        let mergeable = Self.isMergeableFolder(source)
        if source.deletingLastPathComponent().path == folder.path {
            // Explorer: a move into the same folder changes nothing, and a copy is named "name - Copy".
            guard request.kind == .copy else { return }
            let target = UniqueName.copy(name, in: folder, hasExtension: !mergeable)
            record(source, target, transfer(source, to: target, method: method))
            return
        }
        let target = folder.appending(component: name)
        guard UniqueName.isTaken(target) else {
            record(source, target, transfer(source, to: target, method: method))
            return
        }
        if mergeable && Self.isMergeableFolder(target) {
            merge(source, into: target, method: method)
            return
        }
        if name == ".DS_Store" {
            // Finder view settings: the destination's copy stays without a prompt, as in Finder.
            if method != .copy { removeSourceItem(source) }
            countSkipped(source, method)
            return
        }
        switch choice(for: source, existing: target) {
        case .skip:
            countSkipped(source, method)
        case .cancel:
            progress.cancel()
        case .keepBoth:
            let other = UniqueName.keepBoth(name, in: folder, hasExtension: !mergeable)
            record(source, other, transfer(source, to: other, method: method))
        case .replace:
            replace(target, with: source, method: method)
        }
    }

    private func merge(_ source: URL, into target: URL, method: TransferMethod) {
        let children: [URL]
        do {
            children = try FileManager.default.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
        } catch {
            report.failures.append(FileOperationFailure(path: source.path, error: error))
            return
        }
        for child in children {
            if progress.isCancelled { return }
            place(child, into: target, method: method)
        }
        guard method != .copy, !progress.isCancelled else { return }
        // A move that emptied the source folder removes it, as Explorer does after a merge.
        do {
            if try FileManager.default.contentsOfDirectory(atPath: source.path).isEmpty {
                try FileManager.default.removeItem(at: source)
            }
        } catch {
            report.failures.append(FileOperationFailure(path: source.path, error: error))
        }
    }

    /// Moves the existing item to the Trash, then transfers. When the new item does not arrive whole,
    /// what did arrive is removed and the original is moved back from the Trash.
    private func replace(_ existing: URL, with source: URL, method: TransferMethod) {
        var trashedURL: NSURL?
        do {
            try FileManager.default.trashItem(at: existing, resultingItemURL: &trashedURL)
        } catch {
            report.failures.append(FileOperationFailure(path: existing.path, error: error))
            countSkipped(source, method)
            return
        }
        let trashed = trashedURL as URL?
        if trashed == nil { Log.info("trashItem for \(existing.path) returned no Trash location") }
        if transfer(source, to: existing, method: method) == .arrived {
            report.transferred.append(FileOperationRecord(source: source, destination: existing))
            if let trashed { report.replaced.append(FileOperationRecord(source: existing, destination: trashed)) }
            return
        }
        guard let trashed else { return }
        do {
            if UniqueName.isTaken(existing) { try FileManager.default.removeItem(at: existing) }
            try FileManager.default.moveItem(at: trashed, to: existing)
        } catch {
            report.failures.append(FileOperationFailure(path: existing.path, error: error))
            report.replaced.append(FileOperationRecord(source: existing, destination: trashed))
        }
    }

    // MARK: Helpers

    private func transfer(_ source: URL, to target: URL, method: TransferMethod) -> Outcome {
        do {
            let skipped = try FileTransfer.perform(method, source, to: target, progress: progress)
            report.failures += skipped
            return skipped.isEmpty ? .arrived : .partial
        } catch let incomplete as IncompleteTransfer {
            report.failures += incomplete.failures
            return .failed
        } catch is CancellationError {
            return method == .copy && UniqueName.isTaken(target) ? .partial : .failed
        } catch {
            report.failures.append(FileOperationFailure(path: source.path, error: error))
            let nsError = error as NSError
            let targetWasThere = nsError.domain == NSPOSIXErrorDomain && nsError.code == Int(EEXIST)
            return method == .copy && !targetWasThere && UniqueName.isTaken(target) ? .partial : .failed
        }
    }

    private func record(_ source: URL, _ target: URL, _ outcome: Outcome) {
        guard outcome != .failed else { return }
        report.transferred.append(FileOperationRecord(source: source, destination: target))
    }

    private func choice(for source: URL, existing: URL) -> ConflictChoice {
        if let standingChoice { return standingChoice }
        let answer = resolve(ConflictQuestion(source: source, existing: existing))
        if answer.applyToAll && answer.choice != .cancel { standingChoice = answer.choice }
        return answer.choice
    }

    /// Counts skipped copies toward the totals for the bar to reach the end.
    private func countSkipped(_ source: URL, _ method: TransferMethod) {
        guard method != .rename else { return }
        let measured = Self.measure(source)
        progress.addDone(files: measured.files, bytes: measured.bytes)
    }

    private func removeSourceItem(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            report.failures.append(FileOperationFailure(path: url.path, error: error))
        }
    }

    // MARK: Path rules

    /// `url` with symlinks resolved in its parent folders only. A symlink item stays a link and copies as one.
    static func resolvedParent(_ url: URL) -> URL {
        let standard = url.standardizedFileURL
        return standard.deletingLastPathComponent().resolvingSymlinksInPath()
            .appending(component: standard.lastPathComponent)
    }

    /// True when `source` is a folder and `folder` is that folder or inside it.
    static func contains(_ source: URL, _ folder: URL) -> Bool {
        var info = stat()
        guard lstat(source.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return false }
        return folder.path == source.path || folder.path.hasPrefix(source.path + "/")
    }

    /// A folder merges; a package, a symlink, or a file is copied and replaced whole.
    static func isMergeableFolder(_ url: URL) -> Bool {
        var info = stat()
        guard lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return false }
        return (try? url.resourceValues(forKeys: [.isPackageKey]))?.isPackage != true
    }

    /// Entries that are not folders under `url`, files inside packages included, and their bytes. Symlinks are not followed.
    static func measure(_ url: URL) -> (files: Int, bytes: Int64) {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return (0, 0) }
        guard (info.st_mode & S_IFMT) == S_IFDIR else { return (1, Int64(info.st_size)) }
        var files = 0
        var bytes: Int64 = 0
        guard let walker = FileManager.default.enumerator(atPath: url.path) else { return (0, 0) }
        while let relative = walker.nextObject() as? String {
            var entry = stat()
            guard lstat(url.path + "/" + relative, &entry) == 0, (entry.st_mode & S_IFMT) != S_IFDIR else { continue }
            files += 1
            bytes += Int64(entry.st_size)
        }
        return (files, bytes)
    }
}
