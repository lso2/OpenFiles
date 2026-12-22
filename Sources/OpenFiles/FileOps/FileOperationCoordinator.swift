// FileOperationCoordinator.swift
// Runs copies, moves, trashing, deletes, and undo steps on a background queue with a progress window and alerts.
// Exists to give windows, menus, keys, and drop targets one runner and one app-wide undo history.
// Defines: FileOperationCoordinator, Notification.Name.fileOperationFinished
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileOperationCoordinator.swift.md
import AppKit

extension Notification.Name {
    /// Posted after each copy, move, trash, delete, or undo step finishes; search results drop items that are gone.
    nonisolated static let fileOperationFinished = Notification.Name("com.plexpixel.openfiles.fileOperationFinished")
}

final class FileOperationCoordinator {
    static let shared = FileOperationCoordinator()
    /// The one undo history for all windows, returned by each from windowWillReturnUndoManager.
    let undoManager = UndoManager()
    private var progressWindows: Set<ProgressWindowController> = []

    private init() {
        undoManager.levelsOfUndo = 20
    }

    // MARK: Copy and move

    /// Copies or moves the sources into the destination folder. `completion` receives the paths that arrived.
    func transfer(_ request: FileOperationRequest, window: NSWindow?, completion: (([URL]) -> Void)? = nil) {
        guard !request.sources.isEmpty else { return }
        let name = request.kind == .copy ? "Copy" : "Move"
        let verb = request.kind == .copy ? "Copying" : "Moving"
        let headline = "\(verb) \(Self.itemPhrase(request.sources.count)) to \(Self.displayName(request.destination))"
        let progress = OperationProgress()
        let progressWindow = ProgressWindowController(progress: progress, headline: headline)
        let resolver = ConflictPrompt.resolver(window: window, progressWindow: progressWindow)
        run(progress, progressWindow) { progress in
            FileOperationEngine(request: request, progress: progress, resolve: resolver).run()
        } completion: { [weak self] report in
            ErrorAlert.show(operation: name, failures: report.failures, window: window)
            self?.registerUndo(for: request.kind, report: report, name: name)
            completion?(report.transferred.map(\.destination))
        }
    }

    // MARK: Trash and delete

    func moveToTrash(_ urls: [URL], window: NSWindow?) {
        guard !urls.isEmpty else { return }
        run(headline: "Moving \(Self.itemPhrase(urls.count)) to the Trash") { progress in
            Self.trash(urls, progress: progress)
        } completion: { [weak self] report in
            ErrorAlert.show(operation: "Move to Trash", failures: report.failures, window: window)
            if !report.transferred.isEmpty { self?.register(.trashed(report.transferred), name: "Move to Trash") }
        }
    }

    /// Explorer's Shift+Delete: asks first, then deletes without the Trash. No undo step is recorded.
    func deleteImmediately(_ urls: [URL], window: NSWindow?) {
        guard !urls.isEmpty else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = urls.count == 1
            ? "Are you sure you want to permanently delete \"\(urls[0].lastPathComponent)\"?"
            : "Are you sure you want to permanently delete these \(urls.count) items?"
        alert.informativeText = "Deleted items do not go to the Trash, and this can't be undone."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        if let window {
            alert.beginSheetModal(for: window) { [weak self] response in
                if response == .alertFirstButtonReturn { self?.runDelete(urls, window: window) }
            }
        } else if alert.runModal() == .alertFirstButtonReturn {
            runDelete(urls, window: nil)
        }
    }

    private func runDelete(_ urls: [URL], window: NSWindow?) {
        run(headline: "Deleting \(Self.itemPhrase(urls.count))") { progress in
            Self.delete(urls, progress: progress)
        } completion: { report in
            ErrorAlert.show(operation: "Delete", failures: report.failures, window: window)
        }
    }

    nonisolated static func trash(_ urls: [URL], progress: OperationProgress) -> FileOperationReport {
        var report = FileOperationReport()
        progress.addTotals(files: urls.count, bytes: 0)
        for url in urls {
            if progress.isCancelled { break }
            progress.beginFile(named: url.lastPathComponent)
            var result: NSURL?
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: &result)
                if let result = result as URL? {
                    report.transferred.append(FileOperationRecord(source: url, destination: result))
                }
            } catch {
                report.failures.append(FileOperationFailure(path: url.path, error: error))
            }
            progress.addDone(files: 1, bytes: 0)
        }
        report.cancelled = progress.isCancelled
        return report
    }

    nonisolated static func delete(_ urls: [URL], progress: OperationProgress) -> FileOperationReport {
        var report = FileOperationReport()
        progress.addTotals(files: urls.count, bytes: 0)
        for url in urls {
            if progress.isCancelled { break }
            progress.beginFile(named: url.lastPathComponent)
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                report.failures.append(FileOperationFailure(path: url.path, error: error))
            }
            progress.addDone(files: 1, bytes: 0)
        }
        report.cancelled = progress.isCancelled
        return report
    }

    // MARK: Undo

    private func registerUndo(for kind: FileOperationKind, report: FileOperationReport, name: String) {
        var steps: [FileUndoAction] = []
        if !report.replaced.isEmpty { steps.append(.trashed(report.replaced)) }
        if !report.transferred.isEmpty {
            steps.append(kind == .copy ? .created(report.transferred.map(\.destination)) : .moved(report.transferred))
        }
        guard !steps.isEmpty else { return }
        register(steps.count == 1 ? steps[0] : .group(steps), name: name)
    }

    /// Adds one step to the undo history; `name` completes the menu title, as in "Undo Rename".
    func register(_ action: FileUndoAction, name: String) {
        undoManager.registerUndo(withTarget: self) { coordinator in
            MainActor.assumeIsolated { coordinator.reverse(action, name: name) }
        }
        undoManager.setActionName(name)
    }

    /// Runs one undo or redo step in the background. With NSUndoManager recording the opposite step only during
    /// this call, that step is registered here and receives its contents when the background work finishes.
    private func reverse(_ action: FileUndoAction, name: String) {
        let pending = PendingUndoStep()
        undoManager.registerUndo(withTarget: self) { coordinator in
            MainActor.assumeIsolated {
                guard let inverse = pending.action else {
                    Log.info("\(name): the step has no recorded action to reverse")
                    return
                }
                coordinator.reverse(inverse, name: name)
            }
        }
        undoManager.setActionName(name)
        let window = NSApp.keyWindow
        let headline = (undoManager.isUndoing ? "Undo " : "Redo ") + name
        run(headline: headline) { progress in
            FileUndoRunner.reverse(action, progress: progress)
        } completion: { result in
            pending.action = result.inverse
            ErrorAlert.show(operation: headline, failures: result.failures, window: window)
        }
    }

    // MARK: Running

    private func run<Result: Sendable>(headline: String,
                                       work: @escaping @Sendable (OperationProgress) -> Result,
                                       completion: @escaping (Result) -> Void) {
        let progress = OperationProgress()
        run(progress, ProgressWindowController(progress: progress, headline: headline), work: work, completion: completion)
    }

    /// Runs `work` on a background queue, shows `progressWindow` after 1 second, then calls `completion` here.
    private func run<Result: Sendable>(_ progress: OperationProgress, _ progressWindow: ProgressWindowController,
                                       work: @escaping @Sendable (OperationProgress) -> Result,
                                       completion: @escaping (Result) -> Void) {
        progressWindow.showIfStillRunning(after: 1)
        progressWindows.insert(progressWindow)
        Task {
            let result = await withCheckedContinuation { (continuation: CheckedContinuation<Result, Never>) in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: work(progress))
                }
            }
            progressWindow.finish()
            progressWindows.remove(progressWindow)
            completion(result)
            NotificationCenter.default.post(name: .fileOperationFinished, object: nil)
        }
    }

    nonisolated static func itemPhrase(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count) items"
    }

    static func displayName(_ url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
    }
}

/// An undo or redo step registered before its contents are known.
private final class PendingUndoStep {
    var action: FileUndoAction?
}
