// ExplorerSearchActions.swift
// The Search tab's commands: the three locations, the Refine filters, recent searches, file contents, and
// Open file location.
// Exists to give the Search tab's buttons and menus their own actions for changing the shown search.
// Defines: ExplorerWindowController Search actions (searchThisMac, searchCurrentFolder, searchAllSubfolders,
//          refineDate, refineKind, refineSize, runRecentSearch, clearSearchHistory, toggleSearchFileContents,
//          openFileLocation)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerSearchActions.swift.md
import AppKit

extension ExplorerWindowController {
    @objc func searchThisMac(_ sender: Any?) {
        searchAgain(location: .thisMac)
    }

    @objc func searchCurrentFolder(_ sender: Any?) {
        searchAgain(location: .currentFolder)
    }

    @objc func searchAllSubfolders(_ sender: Any?) {
        searchAgain(location: .allSubfolders)
    }

    /// Sent by the Date modified menu: puts datemodified:<value> in the search box text and searches.
    @objc func refineDate(_ sender: Any?) {
        guard let date = SearchDate(rawValue: Self.menuValue(sender)) else { return }
        refine { $0.date = date }
    }

    /// Sent by the Kind menu: puts kind:=<value> in the search box text and searches.
    @objc func refineKind(_ sender: Any?) {
        guard let kind = SearchKind(rawValue: Self.menuValue(sender)) else { return }
        refine { $0.kind = kind }
    }

    /// Sent by the Size menu: puts size:<value> in the search box text and searches.
    @objc func refineSize(_ sender: Any?) {
        guard let size = SearchSize(rawValue: Self.menuValue(sender)) else { return }
        refine { $0.size = size }
    }

    private func refine(_ change: (inout SearchQuery) -> Void) {
        var query = SearchQuery.parse(content.navRow.searchBox.text)
        change(&query)
        content.navRow.searchBox.text = query.text
        search(query.text)
    }

    /// Sent by the Recent searches menu: runs that search again.
    @objc func runRecentSearch(_ sender: Any?) {
        let text = Self.menuValue(sender)
        guard !text.isEmpty else { return }
        content.navRow.searchBox.text = text
        search(text)
    }

    @objc func clearSearchHistory(_ sender: Any?) {
        SettingsStore.shared.update { $0.recentSearches = [] }
    }

    /// Advanced options > File contents: Spotlight also matches text inside files.
    @objc func toggleSearchFileContents(_ sender: Any?) {
        SettingsStore.shared.update { $0.searchFileContents.toggle() }
        searchAgain()
    }

    /// Explorer's Open file location: ends the search and opens the selected result's folder with it selected.
    @objc func openFileLocation(_ sender: Any?) {
        guard let item = selectedItems.first else { return }
        navigate(to: item.deletingLastPathComponent(), kind: .new, selecting: [item])
    }

    private static func menuValue(_ sender: Any?) -> String {
        ((sender as? NSMenuItem)?.representedObject as? String) ?? ""
    }
}
