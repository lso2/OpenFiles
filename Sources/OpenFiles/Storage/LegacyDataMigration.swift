// LegacyDataMigration.swift
// Moves the data saved under the app's earlier name, ExplorerMac, into the OpenFiles data folder and defaults.
// Exists to move app data to the Application Support folder name and defaults domain from the 2026-10-18 rename.
// Defines: LegacyDataMigration
// Notes: docs/notes/app/Sources/OpenFiles/Storage/LegacyDataMigration.swift.md
import Foundation

nonisolated enum LegacyDataMigration {
    static let legacyFolder = AppPaths.applicationSupport.appendingPathComponent("ExplorerMac", isDirectory: true)
    static let legacyDefaultsDomain = "com.plexpixel.explorermac"
    static let itemNames = ["Groups", "settings.json", "uistate.txt", "debug.log"]

    /// Runs before anything reads or writes the data folder. Returns the moves that failed.
    static func run() -> [FileOperationFailure] {
        let result = moveItems(from: legacyFolder, to: AppPaths.supportFolder)
        let keys = moveDefaults()
        if !result.moved.isEmpty || keys > 0 {
            Log.info("moved [\(result.moved.joined(separator: ", "))] and \(keys) defaults key(s) from ExplorerMac")
        }
        return result.failures
    }

    /// Moves each item the target has no copy of yet, points uistate.txt at the target,
    /// and removes the old folder when nothing is left in it.
    static func moveItems(from legacy: URL, to target: URL) -> (moved: [String], failures: [FileOperationFailure]) {
        var moved: [String] = []
        var failures: [FileOperationFailure] = []
        guard exists(legacy) else { return (moved, failures) }
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        } catch {
            return (moved, [FileOperationFailure(path: target.path, error: error)])
        }
        for name in itemNames {
            let source = legacy.appendingPathComponent(name)
            let destination = target.appendingPathComponent(name)
            guard exists(source), !exists(destination) else { continue }
            do {
                try FileManager.default.moveItem(at: source, to: destination)
                moved.append(name)
            } catch {
                failures.append(FileOperationFailure(path: source.path, error: error))
            }
        }
        if moved.contains("uistate.txt") {
            let file = target.appendingPathComponent("uistate.txt")
            do {
                try rewritePaths(in: file, from: legacy, to: target)
            } catch {
                failures.append(FileOperationFailure(path: file.path, error: error))
            }
        }
        // rmdir(2) leaves a folder that still holds an item that did not move.
        rmdir(legacy.path)
        return (moved, failures)
    }

    /// Points each uistate.txt key that holds a path under the old folder, as in "group:<path>|1", at the new folder.
    static func rewritePaths(in file: URL, from legacy: URL, to target: URL) throws {
        let text = try String(contentsOf: file, encoding: .utf8)
        let rewritten = text
            .replacingOccurrences(of: ":" + legacy.path + "/", with: ":" + target.path + "/")
            .replacingOccurrences(of: ":" + legacy.path + "|", with: ":" + target.path + "|")
        guard rewritten != text else { return }
        try rewritten.write(to: file, atomically: true, encoding: .utf8)
    }

    /// Copies each key of the old defaults domain that OpenFiles has not set, then removes the old domain.
    static func moveDefaults() -> Int {
        let defaults = UserDefaults.standard
        guard let legacy = defaults.persistentDomain(forName: legacyDefaultsDomain) else { return 0 }
        let own = Bundle.main.bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) } ?? [:]
        var copied = 0
        for (key, value) in legacy where own[key] == nil {
            defaults.set(value, forKey: key)
            copied += 1
        }
        defaults.removePersistentDomain(forName: legacyDefaultsDomain)
        return copied
    }

    private static func exists(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0
    }
}
