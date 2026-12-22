// SearchBoxView.swift
// Explorer's search box: a bordered field reading "Search <folder>", with a magnifier that turns into a clear button.
// Exists to search 300 ms after typing pauses, search with no pause on Enter, and end the search on Escape or the clear button.
// Defines: SearchBoxView
// Notes: docs/notes/app/Sources/OpenFiles/AddressBar/SearchBoxView.swift.md
import AppKit

final class SearchBoxView: NSView, NSTextFieldDelegate {
    /// Called with the text 300 ms after the last keystroke, and on Enter with no pause.
    var onSearch: ((String) -> Void)?
    /// Called when the field is emptied: by the clear button, by Escape, or by deleting the text.
    var onClear: (() -> Void)?
    /// Called with the text on Enter and when editing ends with text in the field; recent searches keep it.
    var onCommit: ((String) -> Void)?

    let field = NSTextField()
    private let button = NavButton(symbol: "magnifyingglass", label: "Search", pointSize: 12)
    private var pendingSearch: Task<Void, Never>?
    private static let pause: Duration = .milliseconds(300)
    private static let font = NSFont.systemFont(ofSize: 12)

    init() {
        super.init(frame: .zero)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = Self.font
        field.textColor = Theme.textPrimary
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.delegate = self
        field.setAccessibilityLabel("Search")
        button.target = self
        button.action = #selector(buttonClicked(_:))
        for view in [field, button] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        // Magnifier inset measured 8.7 points from the right edge in Explorer.
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            field.trailingAnchor.constraint(equalTo: button.leadingAnchor, constant: -2),
            field.centerYAnchor.constraint(equalTo: centerYAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -3),
            button.centerYAnchor.constraint(equalTo: centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 20),
            button.heightAnchor.constraint(equalToConstant: 19),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    var text: String {
        get { field.stringValue }
        set {
            field.stringValue = newValue
            updateButton()
        }
    }

    func setPlaceholder(_ folderName: String) {
        field.placeholderAttributedString = NSAttributedString(string: "Search \(folderName)", attributes: [
            .foregroundColor: Theme.placeholderText,
            .font: Self.font,
        ])
    }

    func focus() {
        window?.makeFirstResponder(field)
    }

    /// Empties the field without calling `onClear`, for a search ended elsewhere, such as by navigating.
    func reset() {
        pendingSearch?.cancel()
        text = ""
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.navRowBackground.setFill()
        bounds.fill()
        Theme.fieldBorder.setStroke()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()
    }

    // MARK: Typing

    func controlTextDidChange(_ notification: Notification) {
        updateButton()
        pendingSearch?.cancel()
        let typed = text
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty else {
            onClear?()
            return
        }
        pendingSearch = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            guard !Task.isCancelled else { return }
            self?.onSearch?(typed)
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            pendingSearch?.cancel()
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return true }
            onSearch?(text)
            onCommit?(text)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            clear()
            return true
        default:
            return false
        }
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        onCommit?(text)
    }

    @objc private func buttonClicked(_ sender: Any?) {
        if text.isEmpty {
            focus()
        } else {
            clear()
        }
    }

    private func clear() {
        reset()
        onClear?()
    }

    private func updateButton() {
        let empty = text.isEmpty
        button.setSymbol(empty ? "magnifyingglass" : "xmark", label: empty ? "Search" : "Clear the search box", pointSize: 12)
    }
}
