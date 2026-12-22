// FinderPermission.swift
// Asks macOS whether OpenFiles may send Apple Events to Finder, with macOS's question shown when no answer is stored.
// Exists to wait for that answer off the main thread, with the main thread free for the app's windows.
// Defines: FinderPermission
// Notes: docs/notes/app/Sources/OpenFiles/App/FinderPermission.swift.md
import AppKit

nonisolated enum FinderPermission {
    /// The last call made and the status it returned.
    struct Answer: Sendable {
        let call: String
        let status: OSStatus

        var allowed: Bool { status == noErr }

        /// The NSError shown and logged when the answer is not noErr, naming the call that returned it.
        var error: NSError {
            NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [
                NSLocalizedDescriptionKey: "\(call) for com.apple.finder returned \(status).",
            ])
        }
    }

    /// AEDeterminePermissionToAutomateTarget for Finder with askUserIfNeeded true: noErr when allowed,
    /// errAEEventNotPermitted (-1743) when refused, procNotFound (-600) when Finder is not running.
    /// The call blocks until the question is answered, and it is made on a global queue.
    static func ask() async -> Answer {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: determine())
            }
        }
    }

    private static func determine() -> Answer {
        var target = AEAddressDesc()
        let created = "com.apple.finder".withCString { bundleID in
            AECreateDesc(DescType(typeApplicationBundleID), bundleID, strlen(bundleID), &target)
        }
        guard created == noErr else { return Answer(call: "AECreateDesc", status: OSStatus(created)) }
        defer { AEDisposeDesc(&target) }
        let status = AEDeterminePermissionToAutomateTarget(&target, AEEventClass(typeWildCard), AEEventID(typeWildCard), true)
        return Answer(call: "AEDeterminePermissionToAutomateTarget", status: status)
    }
}
