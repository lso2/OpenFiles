// FileCopier.swift
// Copies one item with copyfile(3), reporting bytes to an OperationProgress and stopping inside a file on cancel.
// Exists to copy files with progress and a mid-file stop, using copyfile.
// Defines: FileCopier
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileCopier.swift.md
import Darwin
import Foundation

nonisolated enum FileCopier {
    /// Copies `source` to `destination`, which must not exist. A folder copies whole; a symlink copies as a link.
    /// Returns the entries inside a folder that were skipped after an error.
    /// Throws CancellationError after a cancel, or the NSError of the failure that stopped a single-file copy.
    /// The file being written when the copy stopped is removed; files a folder copy finished before that stay.
    static func copy(_ source: URL, to destination: URL, progress: OperationProgress) throws -> [FileOperationFailure] {
        // With no callbacks during a clone, a cancel made earlier is checked here.
        if progress.isCancelled { throw CancellationError() }
        var info = stat()
        guard lstat(source.path, &info) == 0 else { throw FileOperationError.posix(errno) }
        // copyfile's COPYFILE_EXCL check returns EPERM, not EEXIST, for an existing locked destination.
        var existing = stat()
        if lstat(destination.path, &existing) == 0 { throw FileOperationError.posix(EEXIST) }
        let isTree = (info.st_mode & S_IFMT) == S_IFDIR
        guard let state = copyfile_state_alloc() else { throw FileOperationError.posix(ENOMEM) }
        defer { copyfile_state_free(state) }

        let context = Unmanaged.passRetained(CopyContext(progress: progress))
        defer { context.release() }
        let callback: copyfile_callback_t = copyStatus
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CB), unsafeBitCast(callback, to: UnsafeRawPointer.self))
        copyfile_state_set(state, UInt32(COPYFILE_STATE_STATUS_CTX), context.toOpaque())

        var flags = COPYFILE_ALL | COPYFILE_CLONE | COPYFILE_EXCL | COPYFILE_NOFOLLOW
        if isTree {
            flags |= COPYFILE_RECURSIVE
        } else {
            progress.beginFile(named: source.lastPathComponent)
        }
        let result = copyfile(source.path, destination.path, state, copyfile_flags_t(flags))
        let code = errno
        let copyContext = context.takeUnretainedValue()
        if result == 0 {
            if !isTree { progress.finishFile(bytes: size(at: destination.path)) }
            return copyContext.skipped
        }
        if isTree {
            if let partial = copyContext.currentDestination { unlink(partial) }
        } else if code != EEXIST {
            // With COPYFILE_EXCL, any failure other than EEXIST happened after this copy created the file, or before
            // anything existed there.
            unlink(destination.path)
        }
        if progress.isCancelled { throw CancellationError() }
        throw copyContext.pendingDataError ?? FileOperationError.posix(code)
    }

    /// Size of the item itself, without following a symlink; 0 when lstat fails.
    static func size(at path: String) -> Int64 {
        var info = stat()
        return lstat(path, &info) == 0 ? Int64(info.st_size) : 0
    }
}

/// State shared with copyStatus for one copyfile call. Only the copying thread touches it.
nonisolated private final class CopyContext {
    let progress: OperationProgress
    var currentDestination: String?
    var pendingDataError: NSError?
    var skipped: [FileOperationFailure] = []

    init(progress: OperationProgress) {
        self.progress = progress
    }

    func handle(what: Int32, stage: Int32, code: Int32, state: copyfile_state_t?,
                src: UnsafePointer<CChar>?, dst: UnsafePointer<CChar>?) -> Int32 {
        if progress.isCancelled { return COPYFILE_QUIT }
        if stage == COPYFILE_ERR { return failed(what: what, code: code, src: src, dst: dst) }
        switch (what, stage) {
        case (COPYFILE_COPY_DATA, COPYFILE_PROGRESS):
            var copied: off_t = 0
            if copyfile_state_get(state, UInt32(COPYFILE_STATE_COPIED), &copied) == 0 {
                progress.setFileBytes(Int64(copied))
            }
        case (COPYFILE_RECURSE_FILE, COPYFILE_START):
            let path = dst.map { String(cString: $0) }
            currentDestination = path
            progress.beginFile(named: path.map { ($0 as NSString).lastPathComponent } ?? "")
        case (COPYFILE_RECURSE_FILE, COPYFILE_FINISH):
            progress.finishFile(bytes: currentDestination.map(FileCopier.size(at:)) ?? 0)
            currentDestination = nil
        default:
            break
        }
        return COPYFILE_CONTINUE
    }

    private func failed(what: Int32, code: Int32, src: UnsafePointer<CChar>?, dst: UnsafePointer<CChar>?) -> Int32 {
        let error = FileOperationError.posix(code)
        let sourcePath = src.map { String(cString: $0) } ?? ""
        switch what {
        case COPYFILE_COPY_XATTR:
            Log.debug("copyfile did not copy an extended attribute of \(sourcePath): errno \(code)")
            return COPYFILE_CONTINUE
        case COPYFILE_COPY_DATA:
            // Stops this file's data; in a folder copy the file's own error callback follows and skips it.
            pendingDataError = error
            return COPYFILE_QUIT
        case COPYFILE_RECURSE_FILE:
            skipped.append(FileOperationFailure(path: sourcePath, error: pendingDataError ?? error))
            pendingDataError = nil
            if let dst { unlink(dst) }
            progress.finishFile(bytes: FileCopier.size(at: sourcePath))
            currentDestination = nil
            return COPYFILE_SKIP
        default:
            // A folder, or an entry fts could not read: skipping a folder skips its contents.
            skipped.append(FileOperationFailure(path: sourcePath, error: error))
            return COPYFILE_SKIP
        }
    }
}

/// copyfile's status callback. `ctx` is the CopyContext passed by FileCopier.copy.
nonisolated private func copyStatus(
    _ what: Int32, _ stage: Int32, _ state: copyfile_state_t?,
    _ src: UnsafePointer<CChar>?, _ dst: UnsafePointer<CChar>?, _ ctx: UnsafeMutableRawPointer?
) -> Int32 {
    let code = errno
    guard let ctx else { return COPYFILE_CONTINUE }
    let context = Unmanaged<CopyContext>.fromOpaque(ctx).takeUnretainedValue()
    return context.handle(what: what, stage: stage, code: code, state: state, src: src, dst: dst)
}
