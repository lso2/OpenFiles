// OperationProgress.swift
// Lock-protected counters for one running file operation: totals, work done, the current name, and the cancel flag.
// Exists to pass progress from the copying thread to the progress window on the main thread.
// Defines: OperationProgress
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/OperationProgress.swift.md
import Foundation
import Synchronization

nonisolated final class OperationProgress: Sendable {
    struct Snapshot: Sendable, Equatable {
        var currentName = ""
        var filesDone = 0
        var filesTotal = 0
        var bytesDone: Int64 = 0
        var bytesTotal: Int64 = 0
        var cancelled = false
    }

    private struct State {
        var snapshot = Snapshot()
        /// Bytes done before the current file started; byte updates for that file add to it.
        var fileBase: Int64 = 0
    }

    private let state = Mutex(State())

    var snapshot: Snapshot {
        state.withLock { $0.snapshot }
    }

    var isCancelled: Bool {
        state.withLock { $0.snapshot.cancelled }
    }

    func cancel() {
        state.withLock { $0.snapshot.cancelled = true }
    }

    func addTotals(files: Int, bytes: Int64) {
        state.withLock {
            $0.snapshot.filesTotal += files
            $0.snapshot.bytesTotal += bytes
        }
    }

    func beginFile(named name: String) {
        state.withLock {
            $0.snapshot.currentName = name
            $0.fileBase = $0.snapshot.bytesDone
        }
    }

    /// Bytes copied so far inside the current file.
    func setFileBytes(_ copied: Int64) {
        state.withLock { $0.snapshot.bytesDone = $0.fileBase + copied }
    }

    func finishFile(bytes: Int64) {
        state.withLock {
            $0.snapshot.bytesDone = $0.fileBase + bytes
            $0.fileBase = $0.snapshot.bytesDone
            $0.snapshot.filesDone += 1
        }
    }

    /// Counts work that ended without copying data, such as a rename or a skipped conflict.
    func addDone(files: Int, bytes: Int64) {
        state.withLock {
            $0.snapshot.filesDone += files
            $0.snapshot.bytesDone += bytes
            $0.fileBase = $0.snapshot.bytesDone
        }
    }
}
