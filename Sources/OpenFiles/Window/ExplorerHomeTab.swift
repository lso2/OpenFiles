// ExplorerHomeTab.swift
// The ribbon's Home tab: the Clipboard, Organize, New, Open, and Select groups wired to one window's commands.
// Exists to list every Home button's title, icon, and command in Explorer's order, in one place.
// Defines: ExplorerHomeTab
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerHomeTab.swift.md
import AppKit

enum ExplorerHomeTab {
    static func make(for controller: ExplorerWindowController) -> RibbonTab {
        typealias C = ExplorerWindowController
        let c = controller
        let clipboard = RibbonGroupView("Clipboard", symbol: "doc.on.clipboard", columns: [
            .large(RibbonButton(.large, title: "Pin to\nQuickPane", symbol: "pin", action: #selector(C.pinToQuickPane(_:)),
                                target: c, toolTip: "Pin to QuickPane")),
            .large(RibbonButton(.large, title: "Copy", symbol: "doc.on.doc", action: #selector(C.copy(_:)), target: c)),
            .large(RibbonButton(.large, title: "Paste", symbol: "doc.on.clipboard", action: #selector(C.paste(_:)), target: c)),
            .small([
                RibbonButton(.small, title: "Cut", symbol: "scissors", action: #selector(C.cut(_:)), target: c),
                RibbonButton(.small, title: "Copy path", symbol: "link", action: #selector(C.copyPath(_:)), target: c),
                RibbonButton(.small, title: "Paste alias", symbol: "arrowshape.turn.up.right",
                             action: #selector(C.pasteAlias(_:)), target: c),
            ]),
        ])
        let organize = RibbonGroupView("Organize", symbol: "folder", columns: [
            .large(RibbonButton(.large, title: "Move\nto", symbol: "arrow.forward.folder", action: nil, target: c)
                .withMenu(stateAction: #selector(C.moveItems(_:))) { [weak c] in c?.destinationMenu(.move) }),
            .large(RibbonButton(.large, title: "Copy\nto", symbol: "square.on.square", action: nil, target: c)
                .withMenu(stateAction: #selector(C.copyItems(_:))) { [weak c] in c?.destinationMenu(.copy) }),
            .separator,
            .large(RibbonButton(.large, title: "Delete", symbol: "xmark", iconColor: .systemRed,
                                action: #selector(C.moveToTrash(_:)), target: c)
                .withMenu { [weak c] in c?.deleteMenu() }),
            .large(RibbonButton(.large, title: "Rename", symbol: "character.cursor.ibeam",
                                action: #selector(C.renameSelection(_:)), target: c)),
        ])
        let new = RibbonGroupView("New", symbol: "folder.badge.plus", columns: [
            .large(RibbonButton(.large, title: "New\nfolder", symbol: "folder.badge.plus", action: #selector(C.newFolder(_:)),
                                target: c)),
            .small([
                RibbonButton(.small, title: "New item", symbol: "doc.badge.plus", action: nil, target: c)
                    .withMenu(stateAction: #selector(C.newTextDocument(_:))) { [weak c] in c?.newItemMenu() },
            ]),
        ])
        let open = RibbonGroupView("Open", symbol: "arrow.up.forward.app", columns: [
            .small([
                RibbonButton(.small, title: "Open", symbol: "arrow.up.forward.app", action: #selector(C.openSelectedItems(_:)),
                             target: c)
                    .withMenu { [weak c] in c?.openWithMenu() },
            ]),
        ])
        let select = RibbonGroupView("Select", symbol: "square.grid.2x2.fill", columns: [
            .small([
                RibbonButton(.small, title: "Select all", symbol: "square.grid.2x2.fill", action: #selector(C.selectAllItems(_:)),
                             target: c),
                RibbonButton(.small, title: "Select none", symbol: "square.grid.2x2", action: #selector(C.selectNone(_:)),
                             target: c),
                RibbonButton(.small, title: "Invert selection", symbol: "square.grid.3x3.topleft.filled",
                             action: #selector(C.invertSelection(_:)), target: c),
            ]),
        ])
        return RibbonTab(title: "Home", groups: [clipboard, organize, new, open, select])
    }
}
