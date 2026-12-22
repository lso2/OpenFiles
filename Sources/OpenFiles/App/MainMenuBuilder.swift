// MainMenuBuilder.swift
// Builds the menu bar: app, File, Edit, View, Go, and Window menus with their shortcuts, including the delete key map.
// Exists to build the main menu in code, with Explorer's key shortcuts for every window.
// Defines: MainMenuBuilder
// Notes: docs/notes/app/Sources/OpenFiles/App/MainMenuBuilder.swift.md
import AppKit

enum MainMenuBuilder {
    static func build() -> NSMenu {
        let main = NSMenu()
        main.addItem(holder(appMenu()))
        main.addItem(holder(fileMenu()))
        main.addItem(holder(editMenu()))
        main.addItem(holder(viewMenu()))
        main.addItem(holder(goMenu()))
        let window = windowMenu()
        main.addItem(holder(window))
        NSApp.windowsMenu = window
        return main
    }

    private static func holder(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = menu
        return item
    }

    private static func appMenu() -> NSMenu {
        let menu = NSMenu(title: "OpenFiles")
        menu.addItem(withTitle: "About OpenFiles",
                     action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        let viewer = menu.addItem(withTitle: "Use OpenFiles for Show in Finder",
                                  action: #selector(FileViewerCommand.toggle(_:)), keyEquivalent: "")
        viewer.target = FileViewerCommand.shared
        let allFolders = menu.addItem(withTitle: "Use OpenFiles for All Folders",
                                      action: #selector(AllFoldersCommand.toggle(_:)), keyEquivalent: "")
        allFolders.target = AllFoldersCommand.shared
        menu.addItem(.separator())
        menu.addItem(withTitle: "Hide OpenFiles", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = menu.addItem(withTitle: "Hide Others",
                                  action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit OpenFiles", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private static func fileMenu() -> NSMenu {
        let menu = NSMenu(title: "File")
        menu.addItem(withTitle: "New Window", action: #selector(AppDelegate.newWindow(_:)), keyEquivalent: "n")
        let newFolder = menu.addItem(withTitle: "New Folder",
                                     action: #selector(ExplorerWindowController.newFolder(_:)), keyEquivalent: "n")
        newFolder.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        let rename = menu.addItem(withTitle: "Rename", action: #selector(ExplorerWindowController.renameSelection(_:)),
                                  keyEquivalent: functionKey(NSF2FunctionKey))
        rename.keyEquivalentModifierMask = []
        menu.addItem(withTitle: "Move to Trash", action: #selector(ExplorerWindowController.moveToTrash(_:)),
                     keyEquivalent: deleteKey)
        let deleteNow = menu.addItem(withTitle: "Delete Immediately…",
                                     action: #selector(ExplorerWindowController.deleteImmediately(_:)),
                                     keyEquivalent: deleteKey)
        deleteNow.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(.separator())
        menu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        return menu
    }

    // Undo and Redo go to the key window, which titles them from its undo manager, as in "Undo Rename".
    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: "Edit")
        menu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = menu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(.separator())
        menu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        let copyPath = menu.addItem(withTitle: "Copy Path", action: #selector(ExplorerWindowController.copyPath(_:)),
                                    keyEquivalent: "c")
        copyPath.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Find…", action: #selector(ExplorerWindowController.focusSearch(_:)), keyEquivalent: "f")
        // A hidden second Find item has the F3 key, as in Explorer.
        let f3 = menu.addItem(withTitle: "Find…", action: #selector(ExplorerWindowController.focusSearch(_:)),
                              keyEquivalent: functionKey(NSF3FunctionKey))
        f3.keyEquivalentModifierMask = []
        f3.isHidden = true
        f3.allowsKeyEquivalentWhenHidden = true
        return menu
    }

    /// The delete key as a key equivalent; it shows as ⌫ in the menu.
    private static let deleteKey = String(Character(UnicodeScalar(UInt8(NSBackspaceCharacter))))

    private static func viewMenu() -> NSMenu {
        let menu = NSMenu(title: "View")
        // Titled Minimize the Ribbon or Expand the Ribbon by the window's validateMenuItem.
        let ribbon = menu.addItem(withTitle: "Minimize the Ribbon",
                                  action: #selector(ExplorerWindowController.toggleRibbon(_:)), keyEquivalent: "t")
        ribbon.keyEquivalentModifierMask = [.command, .option]
        // ⌃⌘S is Finder's Show Sidebar key.
        let pane = menu.addItem(withTitle: "Navigation Pane",
                                action: #selector(ExplorerWindowController.toggleNavigationPane(_:)), keyEquivalent: "s")
        pane.keyEquivalentModifierMask = [.command, .control]
        menu.addItem(.separator())
        menu.addItem(withTitle: "Item Check Boxes",
                     action: #selector(ExplorerWindowController.toggleItemCheckBoxes(_:)), keyEquivalent: "")
        let hidden = menu.addItem(withTitle: "Hidden Items",
                                  action: #selector(ExplorerWindowController.toggleHiddenItems(_:)), keyEquivalent: ".")
        hidden.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(withTitle: "File Name Extensions",
                     action: #selector(ExplorerWindowController.toggleFileNameExtensions(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Size All Columns to Fit",
                     action: #selector(ExplorerWindowController.sizeColumnsToFit(_:)), keyEquivalent: "")
        return menu
    }

    private static func goMenu() -> NSMenu {
        let menu = NSMenu(title: "Go")
        menu.addItem(withTitle: "Back", action: #selector(ExplorerWindowController.goBack(_:)), keyEquivalent: "[")
        menu.addItem(withTitle: "Forward", action: #selector(ExplorerWindowController.goForward(_:)), keyEquivalent: "]")
        let up = menu.addItem(withTitle: "Up", action: #selector(ExplorerWindowController.goUp(_:)),
                              keyEquivalent: functionKey(NSUpArrowFunctionKey))
        up.keyEquivalentModifierMask = [.command]
        menu.addItem(.separator())
        menu.addItem(withTitle: "Edit Address", action: #selector(ExplorerWindowController.editAddress(_:)), keyEquivalent: "l")
        menu.addItem(withTitle: "Refresh", action: #selector(ExplorerWindowController.refresh(_:)), keyEquivalent: "r")
        // A hidden second Refresh item has the F5 key, as in Explorer.
        let f5 = menu.addItem(withTitle: "Refresh", action: #selector(ExplorerWindowController.refresh(_:)),
                              keyEquivalent: functionKey(NSF5FunctionKey))
        f5.keyEquivalentModifierMask = []
        f5.isHidden = true
        f5.allowsKeyEquivalentWhenHidden = true
        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: "Window")
        menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        menu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        return menu
    }

    private static func functionKey(_ code: Int) -> String {
        String(Character(UnicodeScalar(UInt32(code))!))
    }
}
