// RibbonDropDown.swift
// Watches for the events that close the commands a minimized ribbon shows over the window.
// Exists to close the drop-down on a click outside it, on Escape, or when the window stops being main.
// Defines: RibbonDropDown
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonDropDown.swift.md
import AppKit

final class RibbonDropDown {
    private var monitor: Any?
    private var observer: NSObjectProtocol?

    var isWatching: Bool {
        monitor != nil
    }

    /// Calls `close` on the first click outside `keep` in `window`, a click in another window, Escape,
    /// or `window` resigning main. Clicks in child windows of `window`, such as a group's panel, are kept.
    func watch(_ window: NSWindow, keep: [NSView], close: @escaping @MainActor () -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]) {
            [weak window] event in
            guard let window else { return event }
            if event.type == .keyDown {
                guard event.keyCode == 53 else { return event }
                close()
                return nil
            }
            if let clicked = event.window, clicked !== window {
                if clicked.parent !== window { close() }
                return event
            }
            let inside = keep.contains { view in
                view.window === window && view.bounds.contains(view.convert(event.locationInWindow, from: nil))
            }
            if !inside { close() }
            return event
        }
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignMainNotification, object: window, queue: .main
        ) { _ in
            MainActor.assumeIsolated { close() }
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil
        observer = nil
    }
}
