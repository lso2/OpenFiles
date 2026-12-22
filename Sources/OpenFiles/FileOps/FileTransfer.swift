// FileTransfer.swift
// Puts one item at one exact path: a copy, a rename within a volume, or a copy to another volume then a delete.
// Exists to move items with one set of progress and error rules for both the engine and the undo runner.
// Defines: FileTransfer, IncompleteTransfer
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileTransfer.swift.md
import Darwin
import Foundation

/// Thrown by a move to another volume when some entries did not copy. The copy is removed and the original stays.
nonisolated struct IncompleteTransfer: Error {
    let failures: [FileOperationFailure]
}

nonisolated enum FileTransfer {
    /// Rename for a move within one volume, copy then delete for a move to another volume.
    static func method(for kind: FileOperationKind, source: URL, destinationFolder: URL) -> TransferMethod {
        guard kind == .move else { return .copy }
        return sameVolume(source, destinationFolder) ? .rename : .copyThenDelete
    }

    /// Compares st_dev of the item (lstat) and the folder (stat). False when either call fails.
    static func sameVolume(_ item: URL, _ folder: URL) -> Bool {
        var itemInfo = stat()
        var folderInfo = stat()
        guard lstat(item.path, &itemInfo) == 0, stat(folder.path, &folderInfo) == 0 else { return false }
        return itemInfo.st_dev == folderInfo.st_dev
    }

    /// True when both paths lead to one item: same device and inode, without following symlinks.
    static func isSameFile(_ a: URL, _ b: URL) -> Bool {
        var aInfo = stat()
        var bInfo = stat()
        guard lstat(a.path, &aInfo) == 0, lstat(b.path, &bInfo) == 0 else { return false }
        return aInfo.st_dev == bInfo.st_dev && aInfo.st_ino == bInfo.st_ino
    }

    /// Puts `source` at `target`, which must not exist. Returns entries a folder copy skipped after errors.
    /// Throws CancellationError after a cancel, IncompleteTransfer, or the NSError of the call that failed.
    static func perform(_ method: TransferMethod, _ source: URL, to target: URL,
                        progress: OperationProgress) throws -> [FileOperationFailure] {
        switch method {
        case .copy:
            return try FileCopier.copy(source, to: target, progress: progress)
        case .copyThenDelete:
            return try copyThenDelete(source, to: target, progress: progress)
        case .rename:
            progress.beginFile(named: source.lastPathComponent)
            if renamex_np(source.path, target.path, UInt32(RENAME_EXCL)) == 0 { return [] }
            var code = errno
            if code == EEXIST && isSameFile(source, target) {
                // A change of letter case only: on a case-insensitive volume the new name already finds this file.
                if rename(source.path, target.path) == 0 { return [] }
                code = errno
            }
            if code == ENOTSUP {
                // For file systems that refuse RENAME_EXCL, the target is checked first and a plain rename follows.
                if UniqueName.isTaken(target) { throw FileOperationError.posix(EEXIST) }
                if rename(source.path, target.path) == 0 { return [] }
                code = errno
            }
            guard code == EXDEV else { throw FileOperationError.posix(code) }
            Log.info("rename of \(source.path) returned EXDEV; copying it, then deleting the original")
            return try copyThenDelete(source, to: target, progress: progress)
        }
    }

    private static func copyThenDelete(_ source: URL, to target: URL,
                                       progress: OperationProgress) throws -> [FileOperationFailure] {
        let skipped: [FileOperationFailure]
        do {
            skipped = try FileCopier.copy(source, to: target, progress: progress)
        } catch {
            let nsError = error as NSError
            if !(nsError.domain == NSPOSIXErrorDomain && nsError.code == Int(EEXIST)) {
                try? FileManager.default.removeItem(at: target)
            }
            throw error
        }
        guard skipped.isEmpty else {
            // Deleting the original now would lose the entries that did not copy.
            do {
                try FileManager.default.removeItem(at: target)
            } catch {
                throw IncompleteTransfer(failures: skipped + [FileOperationFailure(path: target.path, error: error)])
            }
            throw IncompleteTransfer(failures: skipped)
        }
        do {
            try FileManager.default.removeItem(at: source)
        } catch {
            return [FileOperationFailure(path: source.path, error: error)]
        }
        return []
    }
}
