// FileUndo.swift
// Undo records for file commands, and the runner that reverses one and returns the record that redoes it.
// Exists to record every command's changes in one form and to run undo and redo through one code path.
// Defines: FileUndoAction, FileUndoResult, FileUndoRunner
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileUndo.swift.md
import Foundation

nonisolated indirect enum FileUndoAction: Sendable {
    /// Items now at `destination` that were at `source`.
    case moved([FileOperationRecord])
    /// Items now in the Trash at `destination` that were at `source`.
    case trashed([FileOperationRecord])
    /// Items that did not exist before.
    case created([URL])
    /// Actions in the order they happened.
    case group([FileUndoAction])

    var itemCount: Int {
        switch self {
        case .moved(let records), .trashed(let records): records.count
        case .created(let urls): urls.count
        case .group(let actions): actions.reduce(0) { $0 + $1.itemCount }
        }
    }
}

nonisolated struct FileUndoResult: Sendable {
    /// The redo step: reverses the undo just run.
    let inverse: FileUndoAction
    let failures: [FileOperationFailure]
}

nonisolated enum FileUndoRunner {
    static func reverse(_ action: FileUndoAction, progress: OperationProgress) -> FileUndoResult {
        progress.addTotals(files: action.itemCount, bytes: 0)
        var failures: [FileOperationFailure] = []
        let inverse = reverse(action, progress: progress, failures: &failures)
        return FileUndoResult(inverse: inverse, failures: failures)
    }

    private static func reverse(_ action: FileUndoAction, progress: OperationProgress,
                                failures: inout [FileOperationFailure]) -> FileUndoAction {
        switch action {
        case .moved(let records):
            var done: [FileOperationRecord] = []
            for record in records.reversed() where !progress.isCancelled {
                if moveBack(record.destination, to: record.source, progress: progress, failures: &failures) {
                    done.append(FileOperationRecord(source: record.destination, destination: record.source))
                }
            }
            return .moved(done)
        case .trashed(let records):
            var restored: [URL] = []
            for record in records.reversed() where !progress.isCancelled {
                if moveBack(record.destination, to: record.source, progress: progress, failures: &failures) {
                    restored.append(record.source)
                }
            }
            return .created(restored)
        case .created(let urls):
            var trashed: [FileOperationRecord] = []
            for url in urls.reversed() where !progress.isCancelled {
                progress.beginFile(named: url.lastPathComponent)
                var result: NSURL?
                do {
                    try FileManager.default.trashItem(at: url, resultingItemURL: &result)
                    if let result = result as URL? { trashed.append(FileOperationRecord(source: url, destination: result)) }
                } catch {
                    failures.append(FileOperationFailure(path: url.path, error: error))
                }
                progress.addDone(files: 1, bytes: 0)
            }
            return .trashed(trashed)
        case .group(let actions):
            var inverses: [FileUndoAction] = []
            for inner in actions.reversed() where !progress.isCancelled {
                inverses.append(reverse(inner, progress: progress, failures: &failures))
            }
            return .group(inverses)
        }
    }

    /// Moves `current` to the exact path `original`, recreating the folders above it when they are gone.
    private static func moveBack(_ current: URL, to original: URL, progress: OperationProgress,
                                 failures: inout [FileOperationFailure]) -> Bool {
        let folder = original.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let method = FileTransfer.method(for: .move, source: current, destinationFolder: folder)
            failures += try FileTransfer.perform(method, current, to: original, progress: progress)
            if method == .rename { progress.addDone(files: 1, bytes: 0) }
            return true
        } catch let incomplete as IncompleteTransfer {
            failures += incomplete.failures
        } catch {
            failures.append(FileOperationFailure(path: current.path, error: error))
        }
        return false
    }
}
