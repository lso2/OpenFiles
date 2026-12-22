// FolderEventWatcher.swift
// FSEvents watch on a folder tree that reports the changed paths on the main thread after changes settle.
// Exists to report file changes on disk in the Groups folder and in each window's open folder.
// Defines: FolderEventWatcher
// Notes: docs/notes/app/Sources/OpenFiles/Storage/FolderEventWatcher.swift.md
import CoreServices
import Foundation

final class FolderEventWatcher {
    private var stream: FSEventStreamRef?
    private let onChange: ([String]) -> Void

    /// The owner calls stop() before releasing the watcher; the stream holds an unretained pointer to it.
    init(path: String, latency: TimeInterval = 0.25, onChange: @escaping ([String]) -> Void) {
        self.onChange = onChange
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagWatchRoot)
        stream = FSEventStreamCreate(
            kCFAllocatorDefault, folderEventCallback, &context, [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency, flags)
        if let stream {
            FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
            FSEventStreamStart(stream)
        } else {
            Log.info("FSEventStreamCreate returned nil for \(path)")
        }
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    fileprivate func fire(_ paths: [String]) {
        onChange(paths)
    }
}

// With the stream scheduled on the main queue, the callback runs on the main thread.
// With kFSEventStreamCreateFlagUseCFTypes, `paths` is a CFArray of CFString.
nonisolated private func folderEventCallback(
    _ stream: ConstFSEventStreamRef, _ info: UnsafeMutableRawPointer?, _ count: Int,
    _ paths: UnsafeMutableRawPointer, _ flags: UnsafePointer<FSEventStreamEventFlags>,
    _ ids: UnsafePointer<FSEventStreamEventId>
) {
    guard let info else { return }
    let watcher = Unmanaged<FolderEventWatcher>.fromOpaque(info).takeUnretainedValue()
    let changed = (unsafeBitCast(paths, to: NSArray.self) as? [String]) ?? []
    MainActor.assumeIsolated {
        watcher.fire(changed)
    }
}
