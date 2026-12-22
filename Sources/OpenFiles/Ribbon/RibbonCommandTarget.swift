// RibbonCommandTarget.swift
// The object ribbon buttons send their actions to, and the state it reports for each command.
// Exists to separate the ribbon views from the window controller that implements the commands.
// Defines: RibbonCommandTarget, RibbonCommandState
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonCommandTarget.swift.md
import AppKit

struct RibbonCommandState {
    var isEnabled: Bool
    /// Set for commands that turn something on and off; nil for the rest.
    var isChecked: Bool? = nil
}

protocol RibbonCommandTarget: AnyObject {
    /// Enabled and checked state of the command `action`, read each time the ribbon refreshes.
    func ribbonState(of action: Selector) -> RibbonCommandState
}
