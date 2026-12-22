// PinnedModels.swift
// Values for QuickPane's groups, tabs, and pins as read from the Groups folder.
// Exists to define the plain values passed from the folder scan, off the main thread, to the pane.
// Defines: PinnedFolder, PinnedTab, PinnedGroup, PinPlace
// Notes: docs/notes/app/Sources/OpenFiles/Storage/PinnedModels.swift.md
import Foundation

/// One pin: an alias file inside a tab folder.
nonisolated struct PinnedFolder: Sendable, Hashable {
    let displayName: String
    let linkURL: URL
    /// The alias target, or nil when the alias could not be resolved.
    let target: URL?
    let order: Int
    let exists: Bool
    let isFolder: Bool
}

/// One tab: a subfolder of a group folder, holding pins.
nonisolated struct PinnedTab: Sendable, Hashable {
    let name: String
    let folder: URL
    let order: Int
    let pins: [PinnedFolder]
}

/// One group: a folder under Groups, holding one or more tabs.
nonisolated struct PinnedGroup: Sendable, Hashable {
    let name: String
    let folder: URL
    let order: Int
    let tabs: [PinnedTab]
}

/// A pin with the tab and group it is in, as the pane's pin menu and pin drags use it.
nonisolated struct PinPlace: Sendable, Hashable {
    let group: PinnedGroup
    let tab: PinnedTab
    let pin: PinnedFolder
}
