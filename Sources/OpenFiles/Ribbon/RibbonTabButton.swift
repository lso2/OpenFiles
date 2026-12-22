// RibbonTabButton.swift
// One tab in the ribbon's tab strip: the filled File tab, or a plain tab that opens into the body when selected.
// Exists to draw Explorer's tabs as flat text with an outlined selected tab.
// Defines: RibbonTabButton
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonTabButton.swift.md
import AppKit

final class RibbonTabButton: NSView {
    enum Style {
        case file, plain
    }

    let title: String
    let style: Style
    /// Drawn open, with the ribbon background and an outline, when the body under it shows this tab's commands.
    var isOpen = false {
        didSet { if oldValue != isOpen { needsDisplay = true } }
    }
    var onClick: (() -> Void)?
    var onDoubleClick: (() -> Void)?

    private static let font = NSFont.systemFont(ofSize: Metrics.ribbonFontSize)
    // File tab measured 56 points wide; other tabs measured 13 points of space each side of the title.
    private static let fileTabWidth: CGFloat = 56
    private static let sidePadding: CGFloat = 13
    private var hoverArea: NSTrackingArea?
    private var hovering = false {
        didSet { if oldValue != hovering { needsDisplay = true } }
    }

    init(_ title: String, style: Style) {
        self.title = title
        self.style = style
        super.init(frame: .zero)
        setFrameSize(intrinsicContentSize)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    override var intrinsicContentSize: NSSize {
        let text = ceil((title as NSString).size(withAttributes: [.font: Self.font]).width) + Self.sidePadding * 2
        return NSSize(width: style == .file ? max(Self.fileTabWidth, text) : text, height: Metrics.ribbonTabStripHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        switch style {
        case .file:
            (hovering ? Theme.fileTabHover : Theme.fileTabFill).setFill()
            bounds.fill()
            drawTitle(.white)
        case .plain:
            if isOpen {
                Theme.ribbonBackground.setFill()
                bounds.fill()
                Theme.ribbonEdge.setFill()
                NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
                NSRect(x: 0, y: 0, width: 1, height: bounds.height).fill()
                NSRect(x: bounds.width - 1, y: 0, width: 1, height: bounds.height).fill()
            } else if hovering {
                Theme.hoverFill.setFill()
                bounds.fill()
            }
            drawTitle(Theme.ribbonText)
        }
    }

    private func drawTitle(_ color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: Self.font, .foregroundColor: color]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2),
                                 withAttributes: attributes)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            onDoubleClick?()
        } else {
            onClick?()
        }
    }

    // MARK: Accessibility

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        style == .file ? .menuButton : .radioButton
    }

    override func accessibilityLabel() -> String? {
        title
    }

    override func accessibilityValue() -> Any? {
        style == .file ? nil : (isOpen ? 1 : 0)
    }

    override func accessibilityPerformPress() -> Bool {
        onClick?()
        return true
    }
}
