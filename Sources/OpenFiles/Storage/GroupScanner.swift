// GroupScanner.swift
// Reads the Groups folder into groups, tabs, and pins, ordered by their name prefixes.
// Exists to read the folder layout from QuickPane's GroupStore.cs in one place, off the main thread.
// Defines: GroupScanner
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupScanner.swift.md
import Foundation

nonisolated enum GroupScanner {
    static func scan(root: URL) -> [PinnedGroup] {
        var groups: [PinnedGroup] = []
        for groupFolder in subfolders(of: root) {
            let (order, name) = NamePrefix.split(groupFolder.lastPathComponent)
            var tabs: [PinnedTab] = []
            let tabFolders = subfolders(of: groupFolder)
            if tabFolders.isEmpty {
                // A group with no tab folders is one tab holding its own aliases, as in QuickPane.
                tabs.append(PinnedTab(name: name, folder: groupFolder, order: 0, pins: pins(in: groupFolder)))
            } else {
                for tabFolder in tabFolders {
                    let (tabOrder, tabName) = NamePrefix.split(tabFolder.lastPathComponent)
                    tabs.append(PinnedTab(name: tabName, folder: tabFolder, order: tabOrder, pins: pins(in: tabFolder)))
                }
                tabs.sort { ($0.order, $0.name) < ($1.order, $1.name) }
            }
            groups.append(PinnedGroup(name: name, folder: groupFolder, order: order, tabs: tabs))
        }
        return groups.sorted { ($0.order, $0.name) < ($1.order, $1.name) }
    }

    private static func subfolders(of folder: URL) -> [URL] {
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
            return urls.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
        } catch {
            Log.info("group scan of \(folder.path) returned \(error)")
            return []
        }
    }

    private static func pins(in tab: URL) -> [PinnedFolder] {
        let urls: [URL]
        do {
            urls = try FileManager.default.contentsOfDirectory(
                at: tab, includingPropertiesForKeys: [.isAliasFileKey], options: [.skipsHiddenFiles])
        } catch {
            Log.info("pin scan of \(tab.path) returned \(error)")
            return []
        }
        var pins: [PinnedFolder] = []
        for link in urls where (try? link.resourceValues(forKeys: [.isAliasFileKey]))?.isAliasFile == true {
            let (order, name) = NamePrefix.split(link.lastPathComponent)
            let target = try? AliasFile.resolve(link)
            let values = try? target?.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            let isFolder = values?.isDirectory == true && values?.isPackage != true
            pins.append(PinnedFolder(
                displayName: name, linkURL: link, target: target, order: order,
                exists: values != nil, isFolder: isFolder))
        }
        return pins.sorted { ($0.order, $0.displayName) < ($1.order, $1.displayName) }
    }
}
