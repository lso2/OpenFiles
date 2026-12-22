// RenameEditor.swift
// Inline rename in the details list: the name cell's label turns into an edit field until Return, Escape, or a click away.
// Exists to reproduce Explorer's F2 rename, with the name selected up to its extension.
// Defines: RenameEditor
// Notes: docs/notes/app/Sources/OpenFiles/FileList/RenameEditor.swift.md
import AppKit

final class RenameEditor: NSObject, NSTextFieldDelegate {
    private(set) var isActive = false
    private var field: NSTextField?
    private var shownText = ""
    private var onCommit: ((String) -> Void)?
    private var onEnd: (() -> Void)?

    /// Puts `text` in `field` with its first `selectedLength` UTF-16 units selected.
    /// Return or a click away calls `onCommit` with the typed text; Escape does not. `onEnd` runs after either.
    func begin(field: NSTextField, text: String, selectedLength: Int,
               onCommit: @escaping (String) -> Void, onEnd: @escaping () -> Void) {
        guard !isActive, let window = field.window else { return }
        isActive = true
        self.field = field
        self.onCommit = onCommit
        self.onEnd = onEnd
        shownText = field.stringValue
        field.stringValue = text
        field.isEditable = true
        field.isSelectable = true
        // The address field's fill and neutral border, which look the same on a selected row.
        field.drawsBackground = true
        field.backgroundColor = Theme.navRowBackground
        field.textColor = Theme.textPrimary
        field.wantsLayer = true
        field.layer?.borderWidth = 1
        field.effectiveAppearance.performAsCurrentDrawingAppearance {
            field.layer?.borderColor = Theme.fieldBorder.cgColor
        }
        field.focusRingType = .none
        field.delegate = self
        window.makeFirstResponder(field)
        field.currentEditor()?.selectedRange = NSRange(location: 0, length: min(selectedLength, (text as NSString).length))
    }

    // Escape ends the edit without renaming.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)), let field else { return false }
        field.abortEditing()
        finish(commit: false)
        return true
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        finish(commit: true)
    }

    private func finish(commit: Bool) {
        guard isActive, let field else { return }
        let typed = field.stringValue
        let commitAction = onCommit
        let endAction = onEnd
        isActive = false
        self.field = nil
        onCommit = nil
        onEnd = nil
        field.delegate = nil
        field.isEditable = false
        field.isSelectable = false
        field.drawsBackground = false
        field.layer?.borderWidth = 0
        field.textColor = Theme.textPrimary
        field.stringValue = shownText
        if commit { commitAction?(typed) }
        endAction?()
    }
}
