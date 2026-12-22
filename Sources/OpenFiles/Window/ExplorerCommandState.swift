// ExplorerCommandState.swift
// Enabled and checked state of the window's commands, shared by the menu bar, the context menus, and the ribbon.
// Exists to compute each command's state in one switch for every control that shows the command.
// Defines: ExplorerWindowController command state (validateMenuItem, ribbonState, commandState)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerCommandState.swift.md
import AppKit

extension ExplorerWindowController: NSMenuItemValidation, RibbonCommandTarget {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let action = menuItem.action else { return true }
        if action == #selector(toggleRibbon(_:)) {
            menuItem.title = SettingsStore.shared.current.ribbonMinimized ? "Expand the Ribbon" : "Minimize the Ribbon"
        }
        // Menu keys such as ⌘⌫ reach this window even while a text field has the keys.
        let state = commandState(action, typing: window?.firstResponder is NSTextView)
        if let checked = state.isChecked { menuItem.state = checked ? .on : .off }
        return state.isEnabled
    }

    // A ribbon click names its command, and only a rename in progress holds the file commands back.
    func ribbonState(of action: Selector) -> RibbonCommandState {
        commandState(action, typing: content.fileList.renameEditor.isActive)
    }

    /// `typing` turns off the commands that change files or the clipboard.
    func commandState(_ action: Selector, typing: Bool) -> RibbonCommandState {
        let settings = SettingsStore.shared.current
        let selectedCount = content.fileList.tableView.numberOfSelectedRows
        let rowCount = content.fileList.tableView.numberOfRows
        switch action {
        case #selector(goBack(_:)):
            return RibbonCommandState(isEnabled: isSearching || history.backTarget != nil)
        case #selector(goForward(_:)):
            return RibbonCommandState(isEnabled: history.forwardTarget != nil)
        case #selector(goUp(_:)):
            return RibbonCommandState(isEnabled: currentFolder.path != "/")
        case #selector(toggleHiddenItems(_:)):
            return RibbonCommandState(isEnabled: true, isChecked: settings.showHiddenItems)
        case #selector(toggleFileNameExtensions(_:)):
            return RibbonCommandState(isEnabled: true, isChecked: settings.showFileNameExtensions)
        case #selector(toggleItemCheckBoxes(_:)):
            return RibbonCommandState(isEnabled: true, isChecked: settings.itemCheckBoxes)
        case #selector(toggleNavigationPane(_:)):
            return RibbonCommandState(isEnabled: true, isChecked: !settings.sidebarCollapsed)
        case #selector(hideSelectedItems(_:)):
            return RibbonCommandState(isEnabled: !typing && selectedCount > 0)
        case #selector(cut(_:)), #selector(copy(_:)), #selector(copyPath(_:)), #selector(moveToTrash(_:)),
             #selector(deleteImmediately(_:)), #selector(moveItems(_:)), #selector(copyItems(_:)):
            return RibbonCommandState(isEnabled: !typing && selectedCount > 0)
        case #selector(renameSelection(_:)):
            return RibbonCommandState(isEnabled: !typing && selectedCount == 1)
        // Search results have no open folder to paste or create items in.
        case #selector(paste(_:)), #selector(pasteAlias(_:)):
            return RibbonCommandState(isEnabled: !typing && !isSearching && FilePasteboard.shared.canPaste)
        case #selector(newFolder(_:)), #selector(newTextDocument(_:)):
            return RibbonCommandState(isEnabled: !typing && !isSearching)
        case #selector(searchThisMac(_:)):
            return RibbonCommandState(isEnabled: isSearching, isChecked: activeSearch?.location == .thisMac)
        case #selector(searchCurrentFolder(_:)):
            return RibbonCommandState(isEnabled: isSearching, isChecked: activeSearch?.location == .currentFolder)
        case #selector(searchAllSubfolders(_:)):
            return RibbonCommandState(isEnabled: isSearching, isChecked: activeSearch?.location == .allSubfolders)
        case #selector(refineDate(_:)), #selector(refineKind(_:)), #selector(refineSize(_:)), #selector(closeSearch(_:)):
            return RibbonCommandState(isEnabled: isSearching)
        case #selector(runRecentSearch(_:)):
            return RibbonCommandState(isEnabled: !settings.recentSearches.isEmpty)
        case #selector(toggleSearchFileContents(_:)):
            return RibbonCommandState(isEnabled: true, isChecked: settings.searchFileContents)
        case #selector(openFileLocation(_:)):
            return RibbonCommandState(isEnabled: isSearching && selectedCount == 1)
        case #selector(openSelectedItems(_:)), #selector(openWithApp(_:)):
            return RibbonCommandState(isEnabled: selectedCount > 0)
        case #selector(selectAllItems(_:)), #selector(invertSelection(_:)):
            return RibbonCommandState(isEnabled: rowCount > 0)
        case #selector(selectNone(_:)):
            return RibbonCommandState(isEnabled: selectedCount > 0)
        default:
            return RibbonCommandState(isEnabled: true)
        }
    }
}
