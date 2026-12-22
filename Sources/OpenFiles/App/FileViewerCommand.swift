// FileViewerCommand.swift
// The Use OpenFiles for Show in Finder menu item: its checkmark and the switch between OpenFiles and Finder.
// Exists to show in the app menu the target of other apps' Show in Finder requests, and to change that target with one choice.
// Defines: FileViewerCommand
// Notes: docs/notes/app/Sources/OpenFiles/App/FileViewerCommand.swift.md
import AppKit

final class FileViewerCommand: NSObject, NSMenuItemValidation {
    static let shared = FileViewerCommand()
    private static let preferencesFile = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Preferences/.GlobalPreferences.plist")

    @objc func toggle(_ sender: Any?) {
        let turnOn = !FileViewerSetting.isOpenFiles
        guard FileViewerSetting.useOpenFiles(turnOn) else {
            let error = NSError(domain: "OpenFiles.FileViewer", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "CFPreferencesSynchronize returned false.",
            ])
            ErrorAlert.show(operation: "Set NSFileViewer", path: Self.preferencesFile.path, error: error,
                            window: NSApp.keyWindow)
            return
        }
        Log.info(turnOn ? "NSFileViewer set to \(Bundle.main.bundleIdentifier ?? "")" : "NSFileViewer removed")
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.state = FileViewerSetting.isOpenFiles ? .on : .off
        return true
    }
}
