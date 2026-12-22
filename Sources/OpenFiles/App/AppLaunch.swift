// AppLaunch.swift
// Starts the AppKit application with its delegate, for the executable's main.swift.
// Exists to start the app from library code, called from main.swift in the executable target.
// Defines: AppLaunch
// Notes: docs/notes/app/Sources/OpenFiles/App/AppLaunch.swift.md
import AppKit

public enum AppLaunch {
    /// NSApplication holds its delegate weakly; this reference keeps it for the life of the app.
    private static var delegate: AppDelegate?

    /// Sets the delegate and the regular activation policy, then runs the event loop.
    public static func run() {
        let appDelegate = AppDelegate()
        delegate = appDelegate
        NSApplication.shared.delegate = appDelegate
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.run()
    }
}
