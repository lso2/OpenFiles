// ExplorerFileMenu.swift
// The ribbon's File menu: Open new window, Open Terminal here, Open iTerm2 here, recent locations, and Close.
// Exists to build the File menu from Explorer's items, with Terminal and iTerm2 as its shell commands.
// Defines: ExplorerWindowController File menu (fileMenu, openNewWindowHere, openTerminalHere, openITermHere)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerFileMenu.swift.md
import AppKit

extension ExplorerWindowController {
    private static let terminalID = "com.apple.Terminal"
    private static let iTermID = "com.googlecode.iterm2"

    func fileMenu() -> NSMenu {
        let menu = NSMenu()
        addItem("Open new window", symbol: "macwindow", #selector(openNewWindowHere(_:)), to: menu)
        addItem("Open Terminal here", symbol: "terminal", #selector(openTerminalHere(_:)), to: menu)
        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.iTermID) != nil {
            addItem("Open iTerm2 here", symbol: "terminal", #selector(openITermHere(_:)), to: menu)
        }
        if !history.recent.isEmpty {
            menu.addItem(.separator())
            menu.addItem(NSMenuItem.sectionHeader(title: "Recent locations"))
            for url in history.recent {
                let item = NSMenuItem(title: FileManager.default.displayName(atPath: url.path),
                                      action: #selector(openRecentItem(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = url
                item.image = IconCache.menuIcon(forPath: url.path)
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        let close = NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "")
        close.target = window
        menu.addItem(close)
        return menu
    }

    private func addItem(_ title: String, symbol: String, _ action: Selector, to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        menu.addItem(item)
    }

    @objc func openNewWindowHere(_ sender: Any?) {
        openNewWindow(currentFolder)
    }

    @objc func openTerminalHere(_ sender: Any?) {
        openCurrentFolder(inAppWithID: Self.terminalID)
    }

    @objc func openITermHere(_ sender: Any?) {
        openCurrentFolder(inAppWithID: Self.iTermID)
    }

    // Opening a folder with Terminal or iTerm2 starts a shell in that folder.
    private func openCurrentFolder(inAppWithID bundleID: String) {
        let folder = currentFolder
        let window = self.window
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            Log.info("urlForApplication(withBundleIdentifier: \(bundleID)) returned nil")
            return
        }
        NSWorkspace.shared.open([folder], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            Task { @MainActor in
                ErrorAlert.show(operation: "Open with \(app.path)", path: folder.path, error: error, window: window)
            }
        }
    }
}
