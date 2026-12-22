// LoginItem.swift
// Adds OpenFiles to the user's Login Items, or removes it, through SMAppService.
// Exists to start OpenFiles at login while Use OpenFiles for All Folders is on.
// Defines: LoginItem
// Notes: docs/notes/app/Sources/OpenFiles/App/LoginItem.swift.md
import Foundation
import ServiceManagement

enum LoginItem {
    /// Registers or unregisters the app. Throws the NSError SMAppService returned.
    static func set(_ on: Bool) throws {
        let service = SMAppService.mainApp
        if on {
            guard service.status != .enabled else { return }
            try service.register()
        } else {
            guard service.status == .enabled || service.status == .requiresApproval else { return }
            try service.unregister()
        }
    }

    /// SMAppService's status, spelled as its case name for the log.
    static var statusName: String {
        switch SMAppService.mainApp.status {
        case .enabled: "enabled"
        case .notRegistered: "notRegistered"
        case .requiresApproval: "requiresApproval"
        case .notFound: "notFound"
        @unknown default: "unknown"
        }
    }
}
