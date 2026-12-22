// DropActions.swift
// Carries out a file drop: a move or a copy through the file engine, or aliases for a link drop.
// Exists to pass every drop target's result to the same commands, with progress, prompts, and undo.
// Defines: DropActions
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/DropActions.swift.md
import AppKit

enum DropActions {
    /// `completion` receives the items that arrived in `folder`.
    static func perform(_ sources: [URL], into folder: URL, operation: NSDragOperation, window: NSWindow?,
                        completion: (([URL]) -> Void)? = nil) {
        if operation == .link {
            completion?(FileCommands.makeAliases(of: sources, in: folder, window: window))
            return
        }
        guard operation == .copy || operation == .move else { return }
        let request = FileOperationRequest(kind: operation == .copy ? .copy : .move, sources: sources, destination: folder)
        FileOperationCoordinator.shared.transfer(request, window: window, completion: completion)
    }
}
