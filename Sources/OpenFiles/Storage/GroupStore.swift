// GroupStore.swift
// The current pinned groups, with a notification to the panes after each change.
// Exists to give every window's pane one shared, current copy of the Groups folder.
// Defines: GroupStore, Notification.Name.groupsChanged
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupStore.swift.md
import Foundation

extension Notification.Name {
    nonisolated static let groupsChanged = Notification.Name("com.plexpixel.openfiles.groupsChanged")
}

final class GroupStore {
    static let shared = GroupStore()
    private(set) var groups: [PinnedGroup] = []
    private var watcher: FolderEventWatcher?
    private var scanTask: Task<Void, Never>?

    private init() {}

    /// Seeds and scans off the main thread, where a first-run folder permission prompt cannot hold up the window.
    func start() {
        let root = AppPaths.groupsFolder
        scanTask = Task { [weak self] in
            let scanned = await Task.detached(priority: .utility) {
                do {
                    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                } catch {
                    Log.info("creating \(root.path) returned \(error)")
                }
                GroupSeeder.seedIfEmpty(root: root)
                return GroupScanner.scan(root: root)
            }.value
            guard let self else { return }
            self.groups = scanned
            NotificationCenter.default.post(name: .groupsChanged, object: nil)
            self.watcher = FolderEventWatcher(path: root.path) { [weak self] _ in self?.rescan() }
        }
    }

    func rescan() {
        let root = AppPaths.groupsFolder
        scanTask?.cancel()
        scanTask = Task { [weak self] in
            let scanned = await Task.detached(priority: .utility) { GroupScanner.scan(root: root) }.value
            guard let self, !Task.isCancelled else { return }
            self.groups = scanned
            NotificationCenter.default.post(name: .groupsChanged, object: nil)
        }
    }

    // MARK: Pane state

    func activeTabIndex(of group: PinnedGroup) -> Int {
        let stored = UiStateStore.shared.integer("tab:" + group.folder.path) ?? 0
        return min(max(stored, 0), max(group.tabs.count - 1, 0))
    }

    func setActiveTab(_ index: Int, of group: PinnedGroup) {
        UiStateStore.shared.setInteger("tab:" + group.folder.path, index)
        UiStateStore.shared.setFlag("group:" + group.folder.path, true)
        NotificationCenter.default.post(name: .groupsChanged, object: nil)
    }

    func isExpanded(_ group: PinnedGroup) -> Bool {
        UiStateStore.shared.flag("group:" + group.folder.path, default: true)
    }

    func setExpanded(_ expanded: Bool, of group: PinnedGroup) {
        UiStateStore.shared.setFlag("group:" + group.folder.path, expanded)
        NotificationCenter.default.post(name: .groupsChanged, object: nil)
    }

    // MARK: Changes on disk

    /// Creates a tab folder at the end of the group, as QuickPane's AddTab does. Throws the NSError from the folder calls.
    func addTab(named name: String, to group: PinnedGroup) throws {
        defer { rescan() }
        let clean = GroupFolderEdits.cleanName(name).isEmpty ? "Tab" : GroupFolderEdits.cleanName(name)
        // The pins of a group with no tab folders are moved into its first tab folder, and the pane shows them there.
        try GroupFolderMoves.materializeTab(of: group.folder, name: group.tabs.first?.name ?? group.name)
        let order = GroupFolderMoves.nextOrder(in: group.folder, kind: .folder)
        let folder = group.folder.appending(component: NamePrefix.folderName(order: order, name: clean))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    }

    /// Pins `targets` at the end of the group's active tab, as QuickPane's AddPins does.
    /// Throws the NSError of the folder, move, or alias call that failed.
    func addPins(_ targets: [URL], to group: PinnedGroup) throws {
        let index = activeTabIndex(of: group)
        guard group.tabs.indices.contains(index), !targets.isEmpty else { return }
        let tab = group.tabs[index]
        // A group without tab folders gets its first one, as QuickPane makes its implicit tab real.
        let folder = try GroupFolderMoves.materializeTab(of: group.folder, name: tab.name) ?? tab.folder
        var order = Self.nextPinOrder(in: folder)
        for target in targets {
            try AliasFile.create(at: Self.uniqueLink(in: folder, order: order, name: Self.pinName(for: target)),
                                 pointingTo: target)
            order += 1
        }
        rescan()
    }

    /// Adds a group folder after the last group, with its first tab, as QuickPane's CreateGroup does.
    /// Throws the NSError of the folder creation.
    func createGroup(named name: String) throws -> PinnedGroup {
        let clean = GroupFolderEdits.cleanName(name).isEmpty ? "Group" : GroupFolderEdits.cleanName(name)
        let order = (groups.map(\.order).filter { $0 != Int.max }.max() ?? 0) + 1
        let folder = AppPaths.groupsFolder.appending(component: NamePrefix.folderName(order: order, name: clean))
        let tab = folder.appending(component: NamePrefix.folderName(order: 1, name: clean))
        try FileManager.default.createDirectory(at: tab, withIntermediateDirectories: true)
        return PinnedGroup(name: clean, folder: folder, order: order,
                           tabs: [PinnedTab(name: clean, folder: tab, order: 1, pins: [])])
    }

    private static func nextPinOrder(in folder: URL) -> Int {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return (names.map { NamePrefix.split($0).order }.filter { $0 != Int.max }.max() ?? 0) + 1
    }

    /// "001_Name", then "001_Name (2)" when taken, as QuickPane's UniqueLink names its shortcuts.
    private static func uniqueLink(in folder: URL, order: Int, name: String) -> URL {
        let base = NamePrefix.pinName(order: order, name: name)
        var link = folder.appending(component: base)
        var n = 1
        while UniqueName.isTaken(link) {
            n += 1
            link = folder.appending(component: "\(base) (\(n))")
        }
        return link
    }

    /// The Finder display name, as the seeded pins use, cleaned as GroupFolderEdits.cleanName cleans typed names.
    private static func pinName(for target: URL) -> String {
        let name = GroupFolderEdits.cleanName(FileManager.default.displayName(atPath: target.path))
        return name.isEmpty ? "Folder" : name
    }
}
