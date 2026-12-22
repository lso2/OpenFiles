// AppDelegate.swift
// Application lifecycle: first window, Dock reopen, folders opened with the app, window list.
// Exists to own the list of open Explorer windows and the one call for opening new ones.
// Defines: AppDelegate
// Notes: docs/notes/app/Sources/OpenFiles/App/AppDelegate.swift.md
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controllers: [ExplorerWindowController] = []
    private var migrationFailures: [FileOperationFailure] = []
    private var service: OpenInOpenFilesService?
    /// True when macOS started the app from Login Items, where no first window is opened.
    private var launchedAtLogin = false

    // Runs ahead of application(_:open:), which macOS calls before applicationDidFinishLaunching.
    func applicationWillFinishLaunching(_ notification: Notification) {
        // The open-application event of a login launch has keyAELaunchedAsLogInItem as its keyAEPropData parameter.
        let launch = NSAppleEventManager.shared().currentAppleEvent
        launchedAtLogin = launch?.eventID == kAEOpenApplication
            && launch?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        migrationFailures = LegacyDataMigration.run()
        let service = OpenInOpenFilesService { [weak self] urls in self?.openItems(urls) }
        self.service = service
        NSApp.servicesProvider = service
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.mainMenu = MainMenuBuilder.build()
        GroupStore.shared.start()
        FinderRedirect.shared.onFolders = { [weak self] folders in
            self?.openItems(folders)
            NSApp.activate()
        }
        AllFoldersCommand.shared.startAtLaunch()
        if controllers.isEmpty && !launchedAtLogin {
            openWindow(at: FileManager.default.homeDirectoryForCurrentUser)
        }
        if !launchedAtLogin { NSApp.activate() }
        // Has the system re-read the NSServices entries of installed apps, this build's included.
        NSUpdateDynamicServices()
        Log.info("launched with \(controllers.count) window(s)")
        ErrorAlert.show(operation: "Move ExplorerMac data", failures: migrationFailures, window: controllers.first?.window)
    }

    // Folders opened with this app and Show in Finder requests from other apps are both handled here.
    func application(_ application: NSApplication, open urls: [URL]) {
        Log.info("asked to open \(urls.map(\.path))")
        openItems(urls)
    }

    /// One window per folder: folders open as themselves, and files show selected in their folder.
    func openItems(_ urls: [URL]) {
        for target in WindowTargets.plan(urls) { openWindow(target) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { openWindow(at: FileManager.default.homeDirectoryForCurrentUser) }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    @objc func newWindow(_ sender: Any?) {
        let current = (NSApp.keyWindow?.windowController as? ExplorerWindowController)?.currentFolder
        openWindow(at: current ?? FileManager.default.homeDirectoryForCurrentUser)
    }

    /// Opens a window at a folder, or at a file's parent folder with the file selected.
    func openWindow(at url: URL) {
        for target in WindowTargets.plan([url]) { openWindow(target) }
    }

    private func openWindow(_ target: WindowTarget) {
        let controller = ExplorerWindowController(
            folder: target.folder,
            selecting: target.selecting,
            openNewWindow: { [weak self] url in self?.openWindow(at: url) })
        controller.onClose = { [weak self, weak controller] in
            self?.controllers.removeAll { $0 === controller }
        }
        controllers.append(controller)
        controller.showWindow(nil)
    }
}
