// NavButton.swift
// Flat borderless button with a symbol or a text title and Explorer's hover fill.
// Exists to draw flat address row buttons in Explorer's design.
// Defines: NavButton
// Notes: docs/notes/app/Sources/OpenFiles/AddressBar/NavButton.swift.md
import AppKit

final class NavButton: NSButton {
    private var hoverArea: NSTrackingArea?
    private var hovering = false {
        didSet { needsDisplay = true }
    }

    init(symbol: String, label: String, pointSize: CGFloat = 13) {
        super.init(frame: .zero)
        imagePosition = .imageOnly
        title = ""
        setSymbol(symbol, label: label, pointSize: pointSize)
        configure()
    }

    /// Replaces the symbol and the tooltip; the ribbon's minimize button switches between two chevrons with it.
    func setSymbol(_ symbol: String, label: String, pointSize: CGFloat) {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
            .withSymbolConfiguration(config)
        toolTip = label
    }

    init(title: String, fontSize: CGFloat) {
        super.init(frame: .zero)
        attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: Theme.textPrimary,
            .font: NSFont.systemFont(ofSize: fontSize),
        ])
        imagePosition = .noImage
        configure()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    private func configure() {
        isBordered = false
        focusRingType = .none
        contentTintColor = Theme.textPrimary
        translatesAutoresizingMaskIntoConstraints = false
    }

    override var isEnabled: Bool {
        didSet { contentTintColor = isEnabled ? Theme.textPrimary : Theme.textSecondary }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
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

    override func draw(_ dirtyRect: NSRect) {
        if hovering && isEnabled {
            Theme.hoverFill.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).fill()
        }
        super.draw(dirtyRect)
    }
}
