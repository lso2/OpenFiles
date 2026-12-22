// SettingsStore.swift
// Loads and saves settings.json, the app's persistent preferences.
// Exists to save pane width, pane collapse, the ribbon, the search box, and the View toggles across restarts.
// Defines: AppSettings, SettingsStore, Notification.Name.settingsChanged
// Notes: docs/notes/app/Sources/OpenFiles/Storage/SettingsStore.swift.md
import Foundation

nonisolated struct AppSettings: Codable, Sendable, Equatable {
    var sidebarWidth: Double = 220
    var sidebarCollapsed = false
    var showHiddenItems = false
    var showFileNameExtensions = true
    var itemCheckBoxes = false
    var ribbonMinimized = false
    var searchWidth: Double = 214
    var searchFileContents = true
    /// Most recent first, at most 10.
    var recentSearches: [String] = []
    /// Details list column identifiers in display order, for new windows. Empty until a layout is first saved.
    var columnOrder: [String] = []
    /// Details list column widths by identifier, including the search results Folder column.
    var columnWidths: [String: Double] = [:]
    /// The details list sort, for new windows: a FileSortColumn raw value and its direction.
    var sortColumn = "name"
    var sortAscending = true
    /// Use OpenFiles for All Folders: the Finder redirect and the login item.
    var openAllFolders = false

    init() {}

    // A settings file from an older build still loads, with missing keys left at their defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sidebarWidth = try c.decodeIfPresent(Double.self, forKey: .sidebarWidth) ?? 220
        sidebarCollapsed = try c.decodeIfPresent(Bool.self, forKey: .sidebarCollapsed) ?? false
        showHiddenItems = try c.decodeIfPresent(Bool.self, forKey: .showHiddenItems) ?? false
        showFileNameExtensions = try c.decodeIfPresent(Bool.self, forKey: .showFileNameExtensions) ?? true
        itemCheckBoxes = try c.decodeIfPresent(Bool.self, forKey: .itemCheckBoxes) ?? false
        ribbonMinimized = try c.decodeIfPresent(Bool.self, forKey: .ribbonMinimized) ?? false
        searchWidth = try c.decodeIfPresent(Double.self, forKey: .searchWidth) ?? 214
        searchFileContents = try c.decodeIfPresent(Bool.self, forKey: .searchFileContents) ?? true
        recentSearches = try c.decodeIfPresent([String].self, forKey: .recentSearches) ?? []
        columnOrder = try c.decodeIfPresent([String].self, forKey: .columnOrder) ?? []
        columnWidths = try c.decodeIfPresent([String: Double].self, forKey: .columnWidths) ?? [:]
        sortColumn = try c.decodeIfPresent(String.self, forKey: .sortColumn) ?? "name"
        sortAscending = try c.decodeIfPresent(Bool.self, forKey: .sortAscending) ?? true
        openAllFolders = try c.decodeIfPresent(Bool.self, forKey: .openAllFolders) ?? false
    }
}

extension Notification.Name {
    nonisolated static let settingsChanged = Notification.Name("com.plexpixel.openfiles.settingsChanged")
}

final class SettingsStore {
    static let shared = SettingsStore(file: AppPaths.settingsFile)
    /// The settings.json this store reads and writes. Tests pass a file in their own folder.
    let file: URL
    private(set) var current: AppSettings

    init(file: URL) {
        self.file = file
        current = SettingsStore.read(file)
    }

    func update(_ change: (inout AppSettings) -> Void) {
        change(&current)
        write()
        NotificationCenter.default.post(name: .settingsChanged, object: nil)
    }

    /// Saves the details list layout and sort with no settingsChanged post. The saved values apply to new windows,
    /// and each open window has its own layout until it closes. Values equal to the saved ones are not written again.
    func updateLayout(_ change: (inout AppSettings) -> Void) {
        let saved = current
        change(&current)
        if current != saved { write() }
    }

    /// Puts `text` first in the recent searches, without duplicates, keeping 10.
    func rememberSearch(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, current.recentSearches.first != trimmed else { return }
        update { settings in
            settings.recentSearches.removeAll { $0 == trimmed }
            settings.recentSearches.insert(trimmed, at: 0)
            settings.recentSearches = Array(settings.recentSearches.prefix(10))
        }
    }

    private static func read(_ file: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: file) else { return AppSettings() }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            Log.info("settings.json decode returned \(error)")
            return AppSettings()
        }
    }

    // .atomic writes a temporary file and renames it over settings.json.
    private func write() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(current).write(to: file, options: .atomic)
        } catch {
            Log.info("settings.json write returned \(error)")
        }
    }
}
