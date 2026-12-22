// FileCommands.swift
// The file commands that run to completion on the main thread: rename, new folder, new text document, make alias,
// and copy path.
// Exists to run each command one way for menus, keys, context menus, and drops, and to record it for undo.
// Defines: FileCommands
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FileCommands.swift.md
import AppKit

enum FileCommands {
    /// Renames `url` within its folder after Finder's extension check. Returns the new URL, or nil when nothing changed.
    static func rename(_ url: URL, typed: String, isFolder: Bool, window: NSWindow?) -> URL? {
        let oldName = url.lastPathComponent
        let extensionsShown = SettingsStore.shared.current.showFileNameExtensions
        switch RenameRules.newName(typed: typed, oldName: oldName, isFolder: isFolder, extensionsShown: extensionsShown) {
        case .unchanged:
            return nil
        case .invalid(let message):
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Rename: \(url.path)"
            alert.informativeText = message
            if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
            return nil
        case .rename(let newName):
            if let change = RenameRules.extensionChange(from: oldName, to: newName, isFolder: isFolder),
               !confirmExtensionChange(change) {
                return nil
            }
            let target = url.deletingLastPathComponent().appending(component: newName)
            do {
                _ = try FileTransfer.perform(.rename, url, to: target, progress: OperationProgress())
            } catch {
                ErrorAlert.show(operation: "Rename", path: url.path, error: error, window: window)
                return nil
            }
            FileOperationCoordinator.shared.register(.moved([FileOperationRecord(source: url, destination: target)]),
                                                     name: "Rename")
            return target
        }
    }

    /// Finder's question before an extension changes, answered in a modal alert before the rename continues.
    private static func confirmExtensionChange(_ change: (old: String, new: String)) -> Bool {
        let alert = NSAlert()
        if change.new.isEmpty {
            alert.messageText = "Remove the extension \"\(change.old)\"?"
            alert.addButton(withTitle: "Remove \(change.old)")
        } else if change.old.isEmpty {
            alert.messageText = "Add the extension \"\(change.new)\"?"
            alert.addButton(withTitle: "Add \(change.new)")
        } else {
            alert.messageText = "Change the extension from \"\(change.old)\" to \"\(change.new)\"?"
            alert.addButton(withTitle: "Use \(change.new)")
        }
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Explorer's New folder: "New folder", or "New folder (2)" when that name is taken. Returns the new URL.
    static func newFolder(in folder: URL, window: NSWindow?) -> URL? {
        let target = UniqueName.newFolder(in: folder)
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
        } catch {
            ErrorAlert.show(operation: "New folder", path: target.path, error: error, window: window)
            return nil
        }
        FileOperationCoordinator.shared.register(.created([target]), name: "New Folder")
        return target
    }

    /// Explorer's New > Text Document: an empty "New Text Document.txt", numbered when taken. Returns the new URL.
    static func newTextDocument(in folder: URL, window: NSWindow?) -> URL? {
        let target = UniqueName.newTextDocument(in: folder)
        do {
            try Data().write(to: target, options: .withoutOverwriting)
        } catch {
            ErrorAlert.show(operation: "New text document", path: target.path, error: error, window: window)
            return nil
        }
        FileOperationCoordinator.shared.register(.created([target]), name: "New Text Document")
        return target
    }

    /// Finder aliases of `sources` inside `folder`, named "name alias". Returns the aliases made.
    @discardableResult
    static func makeAliases(of sources: [URL], in folder: URL, window: NSWindow?) -> [URL] {
        var made: [URL] = []
        var failures: [FileOperationFailure] = []
        for source in sources {
            let target = UniqueName.alias(of: source.lastPathComponent, in: folder)
            do {
                try AliasFile.create(at: target, pointingTo: source)
                made.append(target)
            } catch {
                failures.append(FileOperationFailure(path: source.path, error: error))
            }
        }
        ErrorAlert.show(operation: "Make Alias", failures: failures, window: window)
        if !made.isEmpty { FileOperationCoordinator.shared.register(.created(made), name: "Make Alias") }
        return made
    }

    /// Full paths as text, one per line.
    static func copyPaths(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(urls.map(\.path).joined(separator: "\n"), forType: .string)
    }
}
