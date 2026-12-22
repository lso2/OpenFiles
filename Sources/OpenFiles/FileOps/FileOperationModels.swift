// FileOperationModels.swift
// Values that describe a copy or move, a name conflict and its answer, and the outcome.
// Exists to define one set of types for the engine, the prompts, the undo records, and the tests.
// Defines: FileOperationKind, TransferMethod, FileOperationRequest, FileOperationRecord, FileOperationFailure,
//          ConflictChoice, ConflictQuestion, ConflictAnswer, FileOperationReport, FileOperationError
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileOperationModels.swift.md
import Foundation

nonisolated enum FileOperationKind: Sendable {
    case copy, move
}

/// How one item reaches its destination: a copy, a rename on the same volume, or a copy then delete across volumes.
nonisolated enum TransferMethod: Sendable {
    case copy, rename, copyThenDelete
}

nonisolated struct FileOperationRequest: Sendable {
    let kind: FileOperationKind
    let sources: [URL]
    let destination: URL
}

/// One item that went from `source` to `destination`.
nonisolated struct FileOperationRecord: Sendable, Equatable {
    let source: URL
    let destination: URL
}

nonisolated struct FileOperationFailure: Sendable {
    let path: String
    let error: any Error
}

nonisolated enum ConflictChoice: Sendable {
    case replace, skip, keepBoth, cancel
}

nonisolated struct ConflictQuestion: Sendable {
    let source: URL
    let existing: URL
}

nonisolated struct ConflictAnswer: Sendable {
    let choice: ConflictChoice
    let applyToAll: Bool
}

nonisolated struct FileOperationReport: Sendable {
    /// Items now at their destination. In a merge, these are the items placed inside the existing folder.
    var transferred: [FileOperationRecord] = []
    /// Items the Replace answer moved to the Trash: `source` is where they were, `destination` is the Trash copy.
    var replaced: [FileOperationRecord] = []
    var failures: [FileOperationFailure] = []
    var cancelled = false
}

nonisolated enum FileOperationError {
    static let domain = "OpenFiles.FileOperation"

    /// Returned by the engine's own check, which compares the two paths before anything is copied.
    static func destinationInsideSource() -> NSError {
        NSError(domain: domain, code: 1, userInfo: [
            NSLocalizedDescriptionKey: "The destination folder is inside the source folder.",
        ])
    }

    /// The errno a system call set, as an NSError in the POSIX domain.
    static func posix(_ code: Int32) -> NSError {
        NSError(domain: NSPOSIXErrorDomain, code: Int(code))
    }
}
