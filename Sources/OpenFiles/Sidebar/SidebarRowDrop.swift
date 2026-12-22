// SidebarRowDrop.swift
// File drops onto a pane row: files move or copy with no menu, while a folder dropped with no key held opens a menu.
// Exists to reproduce FolderTreeNode.cs OnFileDrop and ShowAmbiguousDropMenu from QuickPane.
// Defines: SidebarRowView drop handling (NSDraggingDestination overrides and the drop menu)
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarRowDrop.swift.md
import AppKit

extension SidebarRowView {
    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dropOperation(for: sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        dropOperation(for: sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        dropHighlighted = false
    }

    override func draggingEnded(_ sender: any NSDraggingInfo) {
        dropHighlighted = false
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        dropHighlighted = false
        guard let folder = dropFolder, let sources = DropRules.fileURLs(from: sender) else { return false }
        let operation = DropRules.operation(info: sender, sources: sources, destination: folder)
        guard !operation.isEmpty else { return false }
        if DropRules.modifierHeld || !sources.contains(where: FileOperationEngine.isMergeableFolder) {
            DropActions.perform(sources, into: folder, operation: operation, window: window)
            return true
        }
        // A folder dropped with no key held gets a menu, as in QuickPane: move here or pin.
        let point = convert(sender.draggingLocation, from: nil)
        Task { [weak self] in self?.showDropMenu(sources: sources, folder: folder, at: point) }
        return true
    }

    private func dropOperation(for info: any NSDraggingInfo) -> NSDragOperation {
        guard let folder = dropFolder, let sources = DropRules.fileURLs(from: info),
              !sources.contains(where: { folder.path == $0.path || folder.path.hasPrefix($0.path + "/") }) else {
            dropHighlighted = false
            return []
        }
        let operation = DropRules.operation(info: info, sources: sources, destination: folder)
        dropHighlighted = !operation.isEmpty
        return operation
    }

    private func showDropMenu(sources: [URL], folder: URL, at point: NSPoint) {
        let leaf = FileManager.default.displayName(atPath: folder.path)
        let window = self.window
        let menu = NSMenu()
        menu.autoenablesItems = false
        // Bold marks the move, as QuickPane marks it.
        menu.addItem(ClosureMenuItem.make("Move into \"\(leaf)\"", bold: true) {
            DropActions.perform(sources, into: folder, operation: .move, window: window)
        })
        menu.addItem(ClosureMenuItem.make("Copy into \"\(leaf)\"") {
            DropActions.perform(sources, into: folder, operation: .copy, window: window)
        })
        menu.addItem(ClosureMenuItem.make("Create alias inside \"\(leaf)\"") {
            DropActions.perform(sources, into: folder, operation: .link, window: window)
        })
        if let pinGroupName, let onPin {
            menu.addItem(ClosureMenuItem.make("Pin to \"\(pinGroupName)\"") { onPin(sources) })
        }
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem.make("Cancel") {})
        menu.popUp(positioning: nil, at: point, in: self)
    }
}
