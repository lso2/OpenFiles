// FileTableSlowClick.swift
// A press on a row of the details list, and Explorer's slow second click that starts rename.
// Exists to start rename when the one selected name is clicked again after the double-click time, as Explorer does.
// Defines: FileTableView.trackRowPress(_:row:at:), FileTableView.cancelSlowClick()
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileTableSlowClick.swift.md
import AppKit

extension FileTableView {
    /// Runs the table's own press handling, then schedules a rename when the press was a slow click:
    /// a plain single click on the name of the row that was already the only selection, in a list that had focus.
    func trackRowPress(_ event: NSEvent, row clicked: Int, at point: NSPoint) {
        let hadFocus = window?.isKeyWindow == true && window?.firstResponder === self
        let soleSelection = selectedRowIndexes == IndexSet(integer: clicked)
        let onName = renameColumn.map { column(at: point) == column(withIdentifier: $0) } ?? false
        let plain = event.clickCount == 1 && event.modifierFlags.intersection([.command, .shift, .option]).isEmpty
        super.mouseDown(with: event)
        // A drag of the row ends the press with a drag event; a click ends it with the mouse-up.
        guard hadFocus, soleSelection, onName, plain,
              window?.currentEvent?.type == .leftMouseUp,
              selectedRowIndexes == IndexSet(integer: clicked) else { return }
        pendingRename = Task { [weak self] in
            try? await Task.sleep(for: .seconds(NSEvent.doubleClickInterval))
            guard !Task.isCancelled, let self, self.window?.isKeyWindow == true,
                  self.selectedRowIndexes == IndexSet(integer: clicked) else { return }
            self.pendingRename = nil
            self.onSlowClick?()
        }
    }

    /// A second click within the double-click time, a key, a right-click, or a reload stops the scheduled rename.
    func cancelSlowClick() {
        pendingRename?.cancel()
        pendingRename = nil
    }
}
