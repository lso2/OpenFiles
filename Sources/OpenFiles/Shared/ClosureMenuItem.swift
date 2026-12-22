// ClosureMenuItem.swift
// Makes a menu item that runs a closure when chosen.
// Exists to attach a closure to each context menu and drop menu item, with no selector per item.
// Defines: ClosureMenuItem
// Notes: docs/notes/app/Sources/OpenFiles/Shared/ClosureMenuItem.swift.md
import AppKit

enum ClosureMenuItem {
    static func make(_ title: String, bold: Bool = false, handler: @escaping () -> Void) -> NSMenuItem {
        let target = ClosureTarget(handler)
        let item = NSMenuItem(title: title, action: #selector(ClosureTarget.run(_:)), keyEquivalent: "")
        item.target = target
        // NSMenuItem holds its target weakly; representedObject keeps this one alive with the item.
        item.representedObject = target
        if bold {
            item.attributedTitle = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold),
            ])
        }
        return item
    }
}

private final class ClosureTarget: NSObject {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    @objc func run(_ sender: Any?) {
        handler()
    }
}
