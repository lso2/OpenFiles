// ExplorerViewTab.swift
// The ribbon's View tab: the Panes, Current view, and Show/hide groups wired to one window's commands.
// Exists to list every View button's title, icon, and command in Explorer's order, in one place.
// Defines: ExplorerViewTab
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerViewTab.swift.md
import AppKit

enum ExplorerViewTab {
    static func make(for controller: ExplorerWindowController) -> RibbonTab {
        typealias C = ExplorerWindowController
        let c = controller
        let panes = RibbonGroupView("Panes", symbol: "sidebar.left", columns: [
            .large(RibbonButton(.large, title: "Navigation\npane", symbol: "sidebar.left", action: nil, target: c)
                .withMenu { [weak c] in c?.navigationPaneMenu() }),
        ])
        let currentView = RibbonGroupView("Current view", symbol: "arrow.up.arrow.down", columns: [
            .large(RibbonButton(.large, title: "Sort\nby", symbol: "arrow.up.arrow.down", action: nil, target: c)
                .withMenu { [weak c] in c?.content.fileList.sortMenu() }),
            .small([
                RibbonButton(.small, title: "Size all columns to fit", symbol: "arrow.left.and.right",
                             action: #selector(C.sizeColumnsToFit(_:)), target: c),
            ]),
        ])
        let showHide = RibbonGroupView("Show/hide", symbol: "eye.slash", columns: [
            .small([
                RibbonButton(.check, title: "Item check boxes", action: #selector(C.toggleItemCheckBoxes(_:)), target: c),
                RibbonButton(.check, title: "File name extensions", action: #selector(C.toggleFileNameExtensions(_:)),
                             target: c),
                RibbonButton(.check, title: "Hidden items", action: #selector(C.toggleHiddenItems(_:)), target: c),
            ]),
            .large(RibbonButton(.large, title: "Hide selected\nitems", symbol: "eye.slash",
                                action: #selector(C.hideSelectedItems(_:)), target: c)),
        ])
        return RibbonTab(title: "View", groups: [panes, currentView, showHide])
    }
}
