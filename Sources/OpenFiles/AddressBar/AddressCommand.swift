// AddressCommand.swift
// Words typed alone in the address bar that run a command in the open folder, as cmd does in Explorer.
// Exists to check typed address bar text against one list of commands before the text is read as a path.
// Defines: AddressCommand
// Notes: docs/notes/app/Sources/OpenFiles/AddressBar/AddressCommand.swift.md
import Foundation

nonisolated enum AddressCommand: Equatable, Sendable {
    /// Terminal in the open folder: Explorer's cmd, or Terminal by name.
    case terminal

    /// The command for `text` typed alone, in any case and with spaces around it; nil for anything else.
    static func command(for text: String) -> AddressCommand? {
        switch text.trimmingCharacters(in: .whitespaces).lowercased() {
        case "cmd", "terminal": .terminal
        default: nil
        }
    }
}
