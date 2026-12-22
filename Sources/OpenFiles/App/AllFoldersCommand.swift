// AllFoldersCommand.swift
// The Use OpenFiles for All Folders menu item: its checkmark, and turning the Finder redirect and the login item on and off.
// Exists to make OpenFiles the app folders open in with one choice, as far as macOS 26 allows.
// Defines: AllFoldersCommand
// Notes: docs/notes/app/Sources/OpenFiles/App/AllFoldersCommand.swift.md
import AppKit

final class AllFoldersCommand: NSObject, NSMenuItemValidation {
    static let shared = AllFoldersCommand()
    private static let finderPath = "/System/Library/CoreServices/Finder.app"
    private static let operation = "Use OpenFiles for All Folders"
    /// True while macOS's question about controlling Finder is open. The menu item is disabled meanwhile.
    private var asking = false

    @objc func toggle(_ sender: Any?) {
        if SettingsStore.shared.current.openAllFolders { turnOff() } else { turnOn() }
    }

    /// Starts the redirect at launch when the setting is on. A refusal or a failed Finder query is shown
    /// and turns the setting off.
    func startAtLaunch() {
        guard SettingsStore.shared.current.openAllFolders else { return }
        asking = true
        Task {
            let answer = await FinderPermission.ask()
            asking = false
            do {
                guard answer.allowed else { throw answer.error }
                try FinderRedirect.shared.start()
            } catch {
                SettingsStore.shared.update { $0.openAllFolders = false }
                ErrorAlert.show(operation: Self.operation, path: Self.finderPath, error: error, window: nil)
            }
        }
    }

    /// The permission answer is awaited first. After a refusal, everything is left off.
    private func turnOn() {
        guard !asking else { return }
        asking = true
        Task {
            let answer = await FinderPermission.ask()
            asking = false
            let window = NSApp.keyWindow
            do {
                guard answer.allowed else { throw answer.error }
                try FinderRedirect.shared.start()
            } catch {
                ErrorAlert.show(operation: Self.operation, path: Self.finderPath, error: error, window: window)
                return
            }
            SettingsStore.shared.update { $0.openAllFolders = true }
            if !FileViewerSetting.isOpenFiles, !FileViewerSetting.useOpenFiles(true) {
                Log.info("NSFileViewer write returned false")
            }
            do {
                try LoginItem.set(true)
            } catch {
                ErrorAlert.show(operation: "Open at login", path: Bundle.main.bundlePath, error: error, window: window)
            }
            Log.info("all folders on; login item \(LoginItem.statusName)")
        }
    }

    private func turnOff() {
        FinderRedirect.shared.stop()
        SettingsStore.shared.update { $0.openAllFolders = false }
        do {
            try LoginItem.set(false)
        } catch {
            ErrorAlert.show(operation: "Open at login", path: Bundle.main.bundlePath, error: error, window: NSApp.keyWindow)
        }
        Log.info("all folders off; login item \(LoginItem.statusName)")
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.state = SettingsStore.shared.current.openAllFolders ? .on : .off
        return !asking
    }
}
