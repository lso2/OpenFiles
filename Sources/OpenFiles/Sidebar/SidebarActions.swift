// SidebarActions.swift
// What a pane row can ask its window to do: go to a folder, open one in a new window, or pin items to a group.
// Exists to connect every row in the pane to its window through one set of closures.
// Defines: SidebarActions
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarActions.swift.md
import Foundation

struct SidebarActions {
    let navigate: (URL) -> Void
    let openInNewWindow: (URL) -> Void
    /// Pins the items to the end of the group's active tab; failures show in the window.
    let pin: ([URL], PinnedGroup) -> Void
}
