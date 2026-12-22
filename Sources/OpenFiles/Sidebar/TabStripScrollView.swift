// TabStripScrollView.swift
// Sideways scroller for a group's tab strip that passes vertical wheel movement to the pane.
// Exists to scroll the tab strip with sideways or Shift-wheel input and pass the vertical wheel to the pane, as QuickPane does.
// Defines: TabStripScrollView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/TabStripScrollView.swift.md
import AppKit

final class TabStripScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        let mostlyVertical = abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX)
        if mostlyVertical && !event.modifierFlags.contains(.shift) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
