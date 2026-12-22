// ConflictPrompt.swift
// The Replace, Skip, Keep Both, and Cancel prompt for a name conflict, with Apply to all.
// Exists to let the engine's background thread wait on an answer collected on the main thread.
// Defines: ConflictPrompt
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/ConflictPrompt.swift.md
import AppKit
import Synchronization

enum ConflictPrompt {
    /// A resolver for FileOperationEngine. It shows the prompt on the main thread and blocks the engine's thread
    /// until the prompt is answered. The operation's progress window is off screen while the prompt is up.
    nonisolated static func resolver(window: NSWindow?, progressWindow: ProgressWindowController) -> FileOperationEngine.Resolver {
        { question in
            let box = AnswerBox()
            let answered = DispatchSemaphore(value: 0)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    progressWindow.hideForPrompt()
                    ask(question, window: window) { answer in
                        progressWindow.showAfterPrompt()
                        box.set(answer)
                        answered.signal()
                    }
                }
            }
            answered.wait()
            return box.get()
        }
    }

    static func ask(_ question: ConflictQuestion, window: NSWindow?,
                    completion: @escaping @MainActor @Sendable (ConflictAnswer) -> Void) {
        let alert = NSAlert()
        let kind = FileOperationEngine.isMergeableFolder(question.existing) ? "folder" : "file"
        alert.messageText = "The destination already has a \(kind) named \"\(question.existing.lastPathComponent)\"."
        alert.informativeText = "New: \(describe(question.source))\nExisting: \(describe(question.existing))"
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Skip")
        alert.addButton(withTitle: "Keep Both")
        alert.addButton(withTitle: "Cancel")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Apply to all"
        let finish: @MainActor @Sendable (NSApplication.ModalResponse) -> Void = { response in
            let choices: [ConflictChoice] = [.replace, .skip, .keepBoth, .cancel]
            let index = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            let choice = choices.indices.contains(index) ? choices[index] : .cancel
            completion(ConflictAnswer(choice: choice, applyToAll: alert.suppressionButton?.state == .on))
        }
        if let window {
            alert.beginSheetModal(for: window, completionHandler: finish)
        } else {
            finish(alert.runModal())
        }
    }

    /// "12 KB, modified 4/20/2026 03:46, in Downloads"
    private static func describe(_ url: URL) -> String {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let size = FileOperationEngine.isMergeableFolder(url) ? "Folder" : FileFormat.size(values?.fileSize.map(Int64.init))
        let folder = FileManager.default.displayName(atPath: url.deletingLastPathComponent().path)
        return "\(size), modified \(FileFormat.date(values?.contentModificationDate)), in \(folder)"
    }
}

/// The answer handed from the main thread to the waiting engine thread.
nonisolated private final class AnswerBox: Sendable {
    private let value = Mutex(ConflictAnswer(choice: .cancel, applyToAll: false))

    func set(_ answer: ConflictAnswer) {
        value.withLock { $0 = answer }
    }

    func get() -> ConflictAnswer {
        value.withLock { $0 }
    }
}
