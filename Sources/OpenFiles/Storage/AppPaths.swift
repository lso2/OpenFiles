// AppPaths.swift
// Locations of OpenFiles' data files under Application Support.
// Exists to define the app data paths once for every reader and writer.
// Defines: AppPaths
// Notes: docs/notes/app/Sources/OpenFiles/Storage/AppPaths.swift.md
import Foundation

nonisolated enum AppPaths {
    static let applicationSupport: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    static let supportFolder = applicationSupport.appendingPathComponent("OpenFiles", isDirectory: true)

    static let groupsFolder = supportFolder.appendingPathComponent("Groups", isDirectory: true)
    static let settingsFile = supportFolder.appendingPathComponent("settings.json")
    static let uiStateFile = supportFolder.appendingPathComponent("uistate.txt")
    static let debugLog = supportFolder.appendingPathComponent("debug.log")
}
