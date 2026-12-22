// ExplorerSearch.swift
// Starts, reruns, and ends this window's search, switching the list, address bar, title, and ribbon into results and back.
// Exists to start and end searches through one set of calls for the search box, the Search tab, Back, and navigation.
// Defines: ActiveSearch, ExplorerWindowController search (isSearching, search, searchAgain, stopSearch, closeSearch,
//          focusSearch)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerSearch.swift.md
import AppKit

/// The search a window shows: the search box text, the folder searched, the Location choice, and the running search.
struct ActiveSearch {
    var text: String
    let folder: URL
    var location: SearchLocation
    var session: SearchSession
}

extension ExplorerWindowController {
    var isSearching: Bool {
        activeSearch != nil
    }

    /// Searches the open folder for `text`, or searches again in the folder of the search already shown.
    func search(_ text: String) {
        guard !SearchQuery.parse(text).isEmpty else {
            closeSearch(nil)
            return
        }
        run(text, in: activeSearch?.folder ?? currentFolder, location: activeSearch?.location ?? .allSubfolders)
    }

    /// Runs the shown search again with its text from the search box, as after a Location or option change.
    func searchAgain() {
        guard let search = activeSearch else { return }
        run(content.navRow.searchBox.text, in: search.folder, location: search.location)
    }

    func searchAgain(location: SearchLocation) {
        guard let search = activeSearch else { return }
        run(search.text, in: search.folder, location: location)
    }

    private func run(_ text: String, in folder: URL, location: SearchLocation) {
        activeSearch?.session.cancel()
        let settings = SettingsStore.shared.current
        let rules = SearchResultRules(query: SearchQuery.parse(text), folder: folder, location: location,
                                      includeHidden: settings.showHiddenItems, now: Date())
        let session = SearchSession(rules, contents: settings.searchFileContents)
        let entering = activeSearch == nil
        activeSearch = ActiveSearch(text: text, folder: folder, location: location, session: session)
        if entering {
            loadTask?.cancel()
            content.navRow.breadcrumb.showSearch(in: folder)
            content.navRow.backButton.isEnabled = true
            window?.title = "Search Results in \(FileManager.default.displayName(atPath: folder.path))"
            content.ribbon.setContextTab(ExplorerSearchTab.make(for: self))
        }
        content.fileList.beginResults(in: folder)
        content.statusBar.isSearching = true
        session.onUpdate = { [weak self] items, finished in
            guard let self else { return }
            if finished { self.content.statusBar.isSearching = false }
            Task { await self.content.fileList.showResults(items) }
        }
        session.start()
        content.ribbon.refreshStates()
    }

    /// Ends the search and leaves the window to show a folder next; navigate(to:kind:selecting:) calls it.
    /// The last text searched goes to Recent searches, along with any text committed with Enter.
    func stopSearch() {
        guard let search = activeSearch else { return }
        SettingsStore.shared.rememberSearch(search.text)
        search.session.cancel()
        activeSearch = nil
        content.statusBar.isSearching = false
        content.navRow.searchBox.reset()
        content.ribbon.setContextTab(nil)
        content.fileList.endResults()
        content.navRow.breadcrumb.show(currentFolder)
        content.navRow.backButton.isEnabled = history.backTarget != nil
        window?.title = FileManager.default.displayName(atPath: currentFolder.path)
    }

    /// Explorer's Close search, Escape in the search box, and Back during a search: the open folder again.
    @objc func closeSearch(_ sender: Any?) {
        guard isSearching else { return }
        stopSearch()
        navigate(to: currentFolder, kind: .reload, selecting: [])
    }

    /// ⌘F and F3, Explorer's Ctrl+F and F3.
    @objc func focusSearch(_ sender: Any?) {
        content.navRow.searchBox.focus()
    }
}
