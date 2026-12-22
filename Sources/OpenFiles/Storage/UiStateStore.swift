// UiStateStore.swift
// Remembered pane state in uistate.txt: expand flags and each group's active tab.
// Exists to save and restore the pane's state in QuickPane's key|value line format (UiState.cs).
// Defines: UiStateStore
// Notes: docs/notes/app/Sources/OpenFiles/Storage/UiStateStore.swift.md
import Foundation

final class UiStateStore {
    static let shared = UiStateStore(file: AppPaths.uiStateFile)
    /// The uistate.txt this store reads and writes. Tests pass a file in their own folder.
    let file: URL
    private var values: [String: String] = [:]

    init(file: URL) {
        self.file = file
        load()
    }

    func flag(_ key: String, default fallback: Bool) -> Bool {
        values[key].map { $0 == "1" } ?? fallback
    }

    func setFlag(_ key: String, _ value: Bool) {
        values[key] = value ? "1" : "0"
        save()
    }

    func integer(_ key: String) -> Int? {
        values[key].flatMap { Int($0) }
    }

    func setInteger(_ key: String, _ value: Int) {
        values[key] = String(value)
        save()
    }

    /// Moves the "group:" and "tab:" entries of renamed or renumbered group folders to their new paths.
    /// In a swap of two groups of one name, a new path is also an old one. Every old key is cleared before any new
    /// key is set.
    func moveGroupKeys(_ renames: [(from: URL, to: URL)]) {
        guard !renames.isEmpty else { return }
        var moved = values
        for prefix in ["group:", "tab:"] {
            let carried = renames.compactMap { rename in values[prefix + rename.from.path].map { (rename.to.path, $0) } }
            for rename in renames { moved[prefix + rename.from.path] = nil }
            for (path, value) in carried { moved[prefix + path] = value }
        }
        values = moved
        save()
    }

    // With "|" allowed in keys, each line splits at its last "|", as UiState.cs does.
    private func load() {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        for line in text.split(separator: "\n") {
            guard let bar = line.lastIndex(of: "|"), bar != line.startIndex else { continue }
            values[String(line[..<bar])] = String(line[line.index(after: bar)...])
        }
    }

    private func save() {
        let text = values.keys.sorted().map { "\($0)|\(values[$0] ?? "")" }.joined(separator: "\n") + "\n"
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: file, atomically: true, encoding: .utf8)
        } catch {
            Log.info("uistate.txt write returned \(error)")
        }
    }
}
