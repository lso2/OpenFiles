// ExplorerSearchTab.swift
// The ribbon's Search tab, shown during a search: the Location, Refine, Options, and Close groups.
// Exists to list every Search button's title, icon, and command in Explorer's order, in one place.
// Defines: ExplorerSearchTab
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerSearchTab.swift.md
import AppKit

enum ExplorerSearchTab {
    static func make(for controller: ExplorerWindowController) -> RibbonTab {
        typealias C = ExplorerWindowController
        let c = controller
        let location = RibbonGroupView("Location", symbol: "desktopcomputer", columns: [
            .large(RibbonButton(.large, title: "This\nMac", symbol: "desktopcomputer", action: #selector(C.searchThisMac(_:)),
                                target: c, toolTip: "Search this Mac")),
            .small([
                RibbonButton(.small, title: "Current folder", symbol: "folder", action: #selector(C.searchCurrentFolder(_:)),
                             target: c),
                RibbonButton(.small, title: "All subfolders", symbol: "list.bullet.indent",
                             action: #selector(C.searchAllSubfolders(_:)), target: c),
            ]),
        ])
        let refine = RibbonGroupView("Refine", symbol: "calendar", columns: [
            .large(RibbonButton(.large, title: "Date\nmodified", symbol: "calendar", action: nil, target: c)
                .withMenu(stateAction: #selector(C.refineDate(_:))) { [weak c] in c?.refineMenu(.date) }),
            .small([
                RibbonButton(.small, title: "Kind", symbol: "doc.text", action: nil, target: c)
                    .withMenu(stateAction: #selector(C.refineKind(_:))) { [weak c] in c?.refineMenu(.kind) },
                RibbonButton(.small, title: "Size", symbol: "ruler", action: nil, target: c)
                    .withMenu(stateAction: #selector(C.refineSize(_:))) { [weak c] in c?.refineMenu(.size) },
            ]),
        ])
        let options = RibbonGroupView("Options", symbol: "slider.horizontal.3", columns: [
            .small([
                RibbonButton(.small, title: "Recent searches", symbol: "clock.arrow.circlepath", action: nil, target: c)
                    .withMenu(stateAction: #selector(C.runRecentSearch(_:))) { [weak c] in c?.recentSearchesMenu() },
                RibbonButton(.small, title: "Advanced options", symbol: "slider.horizontal.3", action: nil, target: c)
                    .withMenu { [weak c] in c?.advancedOptionsMenu() },
                RibbonButton(.small, title: "Open file location", symbol: "arrow.turn.up.right",
                             action: #selector(C.openFileLocation(_:)), target: c),
            ]),
        ])
        let close = RibbonGroupView("Close", symbol: "xmark", columns: [
            .large(RibbonButton(.large, title: "Close\nsearch", symbol: "xmark", iconColor: .systemRed,
                                action: #selector(C.closeSearch(_:)), target: c)),
        ])
        return RibbonTab(title: "Search", groups: [location, refine, options, close])
    }
}
