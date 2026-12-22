// GroupSeeder.swift
// First-run content for the Groups folder: a Library group with Library and System tabs.
// Exists to add default groups to an empty pane, ported from QuickPane's GroupStore.cs SeedDefaultsIfEmpty.
// Defines: GroupSeeder
// Notes: docs/notes/app/Sources/OpenFiles/Storage/GroupSeeder.swift.md
import Foundation

nonisolated enum GroupSeeder {
    static func seedIfEmpty(root: URL) {
        let fm = FileManager.default
        let existing = (try? fm.contentsOfDirectory(atPath: root.path))?.filter { !$0.hasPrefix(".") } ?? []
        guard existing.isEmpty else { return }

        let home = fm.homeDirectoryForCurrentUser
        let group = root.appendingPathComponent(NamePrefix.folderName(order: 1, name: "Library"))
        seedTab(group.appendingPathComponent(NamePrefix.folderName(order: 1, name: "Library")), targets: [
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Documents"),
            home.appendingPathComponent("Pictures"),
            home.appendingPathComponent("Music"),
            home.appendingPathComponent("Movies"),
        ])
        seedTab(group.appendingPathComponent(NamePrefix.folderName(order: 2, name: "System")), targets: [
            home,
            URL(fileURLWithPath: "/"),
            URL(fileURLWithPath: "/Applications"),
            home.appendingPathComponent("Library/Application Support"),
        ])
        Log.info("seeded the Library group in \(root.path)")
    }

    private static func seedTab(_ tab: URL, targets: [URL]) {
        do {
            try FileManager.default.createDirectory(at: tab, withIntermediateDirectories: true)
        } catch {
            Log.info("seed folder \(tab.path) returned \(error)")
            return
        }
        for (index, target) in targets.enumerated() {
            let name = FileManager.default.displayName(atPath: target.path)
            let link = tab.appendingPathComponent(NamePrefix.pinName(order: index + 1, name: name))
            do {
                try AliasFile.create(at: link, pointingTo: target)
            } catch {
                Log.info("seed pin \(target.path) returned \(error)")
            }
        }
    }
}
