// ExplorerSearchMenus.swift
// The menus of the Search tab's Date modified, Kind, Size, Recent searches, and Advanced options buttons.
// Exists to build each menu from the search box text and the settings at the moment the menu is opened.
// Defines: ExplorerWindowController Search menus (RefineFilter, refineMenu, recentSearchesMenu, advancedOptionsMenu)
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerSearchMenus.swift.md
import AppKit

extension ExplorerWindowController {
    enum RefineFilter {
        case date, kind, size
    }

    /// The values of one Refine filter, with a checkmark on the value the search box text already has.
    func refineMenu(_ filter: RefineFilter) -> NSMenu {
        let query = SearchQuery.parse(content.navRow.searchBox.text)
        let menu = NSMenu()
        switch filter {
        case .date:
            for date in SearchDate.allCases {
                menu.addItem(searchItem(date.title, #selector(refineDate(_:)), value: date.rawValue, checked: query.date == date))
            }
        case .kind:
            for kind in SearchKind.allCases {
                menu.addItem(searchItem(kind.title, #selector(refineKind(_:)), value: kind.rawValue, checked: query.kind == kind))
            }
        case .size:
            for size in SearchSize.allCases {
                menu.addItem(searchItem(size.title, #selector(refineSize(_:)), value: size.rawValue, checked: query.size == size))
            }
        }
        return menu
    }

    /// The last 10 searches, newest first, then Clear search history.
    func recentSearchesMenu() -> NSMenu {
        let menu = NSMenu()
        let recent = SettingsStore.shared.current.recentSearches
        for text in recent {
            menu.addItem(searchItem(text, #selector(runRecentSearch(_:)), value: text, checked: false))
        }
        if !recent.isEmpty {
            menu.addItem(.separator())
            menu.addItem(searchItem("Clear search history", #selector(clearSearchHistory(_:)), value: nil, checked: false))
        }
        return menu
    }

    /// Explorer's Advanced options with the one choice that applies here; validateMenuItem sets its checkmark.
    func advancedOptionsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(searchItem("File contents", #selector(toggleSearchFileContents(_:)), value: nil, checked: false))
        return menu
    }

    private func searchItem(_ title: String, _ action: Selector, value: String?, checked: Bool) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        item.state = checked ? .on : .off
        return item
    }
}
