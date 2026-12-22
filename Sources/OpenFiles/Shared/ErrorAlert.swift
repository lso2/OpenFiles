// ErrorAlert.swift
// Alert that reports a failed call with its path and the NSError it returned.
// Exists to show every failure as exactly what the failing call returned, and nothing more.
// Defines: ErrorAlert
// Notes: docs/notes/app/Sources/OpenFiles/Shared/ErrorAlert.swift.md
import AppKit

enum ErrorAlert {
    static func show(operation: String, path: String, error: Error, window: NSWindow?) {
        let nsError = error as NSError
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "\(operation): \(path)"
        alert.informativeText = "\(nsError.domain) \(nsError.code): \(nsError.localizedDescription)"
        Log.info("alert: \(alert.messageText) | \(alert.informativeText)")
        present(alert, window: window)
    }

    /// One alert for all failures of an operation: the first 10 are listed, and each one is logged.
    static func show(operation: String, failures: [FileOperationFailure], window: NSWindow?) {
        guard let first = failures.first else { return }
        guard failures.count > 1 else {
            show(operation: operation, path: first.path, error: first.error, window: window)
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "\(operation): \(failures.count) errors"
        var lines: [String] = []
        for failure in failures {
            let nsError = failure.error as NSError
            let line = "\(failure.path)\n\(nsError.domain) \(nsError.code): \(nsError.localizedDescription)"
            Log.info("alert: \(alert.messageText) | \(line.replacingOccurrences(of: "\n", with: " | "))")
            if lines.count < 10 { lines.append(line) }
        }
        if failures.count > 10 { lines.append("\(failures.count - 10) more are listed in debug.log.") }
        alert.informativeText = lines.joined(separator: "\n\n")
        present(alert, window: window)
    }

    private static func present(_ alert: NSAlert, window: NSWindow?) {
        if let window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}
