// FileViewerSetting.swift
// Reads and changes NSFileViewer, the global default naming the app that other apps' Show in Finder requests go to.
// Exists to point Show in Finder requests at this app, or back at Finder, from the Use OpenFiles for Show in Finder menu item.
// Defines: FileViewerSetting
// Notes: docs/notes/app/Sources/OpenFiles/App/FileViewerSetting.swift.md
import Foundation

enum FileViewerSetting {
    private static let key = "NSFileViewer" as CFString

    /// True when NSFileViewer holds this app's bundle ID. With no value, NSWorkspace sends the requests to Finder.
    static var isOpenFiles: Bool {
        let value = CFPreferencesCopyValue(key, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser,
                                           kCFPreferencesAnyHost)
        return (value as? String) == Bundle.main.bundleIdentifier
    }

    /// Sets NSFileViewer to this app's bundle ID, or removes it. Returns what CFPreferencesSynchronize returned.
    static func useOpenFiles(_ on: Bool) -> Bool {
        let value: CFString? = on ? Bundle.main.bundleIdentifier as CFString? : nil
        CFPreferencesSetValue(key, value, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}
