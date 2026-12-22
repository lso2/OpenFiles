// FileTableView.swift
// The details list table: Explorer's keys, the routing of each mouse press, right-click selection, and the hover highlight.
// Exists to handle Return (open), delete (Back), fn-delete (move to Trash), F2 (rename), and Option-arrows (navigation).
// Defines: FileTableView
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileTableView.swift.md
import AppKit

final class FileTableView: NSTableView {
    var onOpenSelection: (() -> Void)?
    var onBack: (() -> Void)?
    var onForward: (() -> Void)?
    var onUp: (() -> Void)?
    /// A second, slower click on the name of the one selected row (FileTableSlowClick.swift).
    var onSlowClick: (() -> Void)?
    /// The column whose cells a slow click renames.
    var renameColumn: NSUserInterfaceItemIdentifier?
    /// The rename a slow click has scheduled; any other press, key, or reload cancels it.
    var pendingRename: Task<Void, Never>?
    /// The row under the last right-click or Control-click, or -1 for empty space. The context menu reads it.
    private(set) var contextRow = -1
    private var hoverArea: NSTrackingArea?
    private var hoveredRow = -1

    override func keyDown(with event: NSEvent) {
        cancelSlowClick()
        let mods = event.modifierFlags.intersection([.command, .option, .shift, .control])
        switch (event.keyCode, mods) {
        case (36, []), (76, []):            // Return, keypad Enter
            onOpenSelection?()
        case (51, []):                      // the delete key, which sends Backspace
            onBack?()
        case (123, [.option]):              // Option-Left
            onBack?()
        case (124, [.option]):              // Option-Right
            onForward?()
        case (126, [.option]):              // Option-Up
            onUp?()
        case (125, [.command]):             // Command-Down, Finder's open key
            onOpenSelection?()
        case (117, []), (51, [.command]):   // fn-delete (forward delete), Command-delete
            NSApp.sendAction(#selector(ExplorerWindowController.moveToTrash(_:)), to: nil, from: self)
        case (117, [.shift]), (51, [.command, .option]):
            NSApp.sendAction(#selector(ExplorerWindowController.deleteImmediately(_:)), to: nil, from: self)
        case (120, []):                     // F2
            NSApp.sendAction(#selector(ExplorerWindowController.renameSelection(_:)), to: nil, from: self)
        default:
            super.keyDown(with: event)
        }
    }

    // MARK: Context menu

    // Explorer selects the item under a right-click, or clears the selection in empty space, then shows the menu
    // with no outline drawn around the row.
    override func rightMouseDown(with event: NSEvent) {
        cancelSlowClick()
        window?.makeFirstResponder(self)
        contextRow = row(at: convert(event.locationInWindow, from: nil))
        if contextRow < 0 {
            deselectAll(nil)
        } else if !selectedRowIndexes.contains(contextRow) {
            selectRowIndexes([contextRow], byExtendingSelection: false)
        }
        guard let menu else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    /// Control-click opens the context menu, a press below the rows starts the selection box
    /// (FileTableSelectionBox.swift), and a press on a row may become a slow click (FileTableSlowClick.swift).
    override func mouseDown(with event: NSEvent) {
        cancelSlowClick()
        if event.modifierFlags.contains(.control) {
            rightMouseDown(with: event)
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        let clicked = row(at: point)
        if clicked < 0 {
            trackSelectionBox(from: point, event: event)
        } else {
            trackRowPress(event, row: clicked, at: point)
        }
    }

    // MARK: Hover

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        setHoveredRow(row(at: convert(event.locationInWindow, from: nil)))
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        setHoveredRow(-1)
    }

    override func reloadData() {
        cancelSlowClick()
        hoveredRow = -1
        super.reloadData()
    }

    private func setHoveredRow(_ newRow: Int) {
        guard newRow != hoveredRow else { return }
        let oldRow = hoveredRow
        hoveredRow = newRow
        for index in [oldRow, newRow] where index >= 0 && index < numberOfRows {
            (rowView(atRow: index, makeIfNecessary: false) as? FileRowView)?.isHovered = index == newRow
        }
    }
}
