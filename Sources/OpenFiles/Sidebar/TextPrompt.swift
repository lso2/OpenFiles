// TextPrompt.swift
// Modal prompt that asks for a single line of text, such as a new tab name.
// Exists as the equivalent of QuickPane's TextPrompt.cs for naming tabs and groups.
// Defines: TextPrompt
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/TextPrompt.swift.md
import AppKit

enum TextPrompt {
    /// Returns the trimmed text, or nil after Cancel or an empty entry.
    static func ask(_ title: String, initial: String = "") -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = initial
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
