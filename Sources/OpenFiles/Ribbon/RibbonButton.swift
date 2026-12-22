// RibbonButton.swift
// One ribbon command: a large button with its icon over the label, a small one with the icon beside it, or a check box.
// Exists to draw Explorer's flat ribbon buttons with a hover fill.
// Defines: RibbonButton
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonButton.swift.md
import AppKit

final class RibbonButton: NSView {
    enum Style {
        case large, small, check
    }

    let style: Style
    /// Sent to `target` on a click; nil when the button only opens its menu.
    let action: Selector?
    /// Receives `action` and reports the button's state.
    weak var target: RibbonCommandTarget?
    /// For a button without an action: the command whose state enables it, such as the command its menu items send.
    var stateAction: Selector?
    /// Builds the menu when it opens. With an action as well, the label of a large button and the arrow of a
    /// small one open the menu, and the rest runs the action.
    var menuProvider: (() -> NSMenu?)?
    /// Opens a panel under the button on a click. A folded group sets it to open its columns.
    var dropDown: (() -> Void)?
    /// Called after the action runs or the menu closes. RibbonView uses it to close the minimized ribbon's drop-down.
    var onUsed: (() -> Void)?
    var isEnabled = true {
        didSet { if oldValue != isEnabled { needsDisplay = true } }
    }
    var isChecked = false {
        didSet { if oldValue != isChecked { needsDisplay = true } }
    }

    private enum Part {
        case action, menu
    }

    private static let font = NSFont.systemFont(ofSize: Metrics.ribbonFontSize)
    private static let padding: CGFloat = 5
    private static let arrowWidth: CGFloat = 9
    private let lines: [String]
    private let symbolName: String?
    private let iconColor: NSColor?
    private var hoverArea: NSTrackingArea?
    private var hoverPart: Part? {
        didSet { if oldValue != hoverPart { needsDisplay = true } }
    }
    private var pressedPart: Part? {
        didSet { if oldValue != pressedPart { needsDisplay = true } }
    }

    /// `title` breaks into lines at "\n"; a large button shows at most two.
    init(_ style: Style, title: String, symbol: String? = nil, iconColor: NSColor? = nil, action: Selector?,
         target: RibbonCommandTarget? = nil, toolTip: String? = nil) {
        self.style = style
        self.action = action
        self.target = target
        self.symbolName = symbol
        self.iconColor = iconColor
        lines = title.components(separatedBy: "\n")
        super.init(frame: .zero)
        self.toolTip = toolTip ?? lines.joined(separator: " ")
        setFrameSize(intrinsicContentSize)
    }

    /// Attaches a menu built by `provider` each time it opens, and returns the button.
    /// `stateAction` enables a button that has no action of its own.
    func withMenu(stateAction: Selector? = nil, _ provider: @escaping () -> NSMenu?) -> RibbonButton {
        menuProvider = provider
        self.stateAction = stateAction
        refreshSize()
        return self
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    private var hasMenu: Bool {
        menuProvider != nil || dropDown != nil
    }

    private var isSplit: Bool {
        hasMenu && action != nil
    }

    // MARK: Size

    override var intrinsicContentSize: NSSize {
        switch style {
        case .large:
            var widest = lines.map(Self.textWidth).max() ?? 0
            if arrowFollowsLastLine { widest = max(widest, Self.textWidth(lines.last ?? "") + Self.arrowWidth + 2) }
            return NSSize(width: ceil(max(Metrics.ribbonLargeIcon, widest) + Self.padding * 2), height: 70)
        case .small:
            let arrow = hasMenu ? Self.arrowWidth + 3 : 0
            return NSSize(width: ceil(23 + Self.textWidth(lines.joined(separator: " ")) + arrow + 6),
                          height: Metrics.ribbonSmallRowHeight)
        case .check:
            return NSSize(width: ceil(22 + Self.textWidth(lines.joined(separator: " ")) + 6),
                          height: Metrics.ribbonSmallRowHeight)
        }
    }

    /// A large button with a two-line label puts its menu arrow after the second line; with one line, under it.
    private var arrowFollowsLastLine: Bool {
        hasMenu && lines.count > 1
    }

    /// Recomputes the size after a menu provider is attached, which can widen the button.
    func refreshSize() {
        invalidateIntrinsicContentSize()
        setFrameSize(intrinsicContentSize)
    }

    /// Reads enabled and checked state from the target for `action`, or `stateAction` on a menu-only button.
    func validate() {
        guard let target, let command = action ?? stateAction else { return }
        let state = target.ribbonState(of: command)
        isEnabled = state.isEnabled
        if let checked = state.isChecked { isChecked = checked }
    }

    private static func textWidth(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        drawStateFill()
        let textColor = isEnabled ? Theme.ribbonText : Theme.textSecondary
        switch style {
        case .large: drawLarge(textColor)
        case .small: drawSmall(textColor)
        case .check: drawCheck(textColor)
        }
    }

    private func drawStateFill() {
        // A large or small button that is on, such as the chosen search location, keeps the pressed fill.
        if isChecked && style != .check {
            Theme.activeFill.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 2, yRadius: 2).fill()
        }
        for part in [Part.action, Part.menu] {
            let fill: NSColor? = pressedPart == part ? Theme.activeFill
                : (hoverPart != nil && isEnabled && (hoverPart == part || !isSplit) ? Theme.hoverFill : nil)
            guard let fill, let rect = rect(of: part) else { continue }
            fill.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2).fill()
            if !isSplit { return }
        }
    }

    /// The area of `part`; a button that is not split is all one part.
    private func rect(of part: Part) -> NSRect? {
        guard isSplit else { return part == .action ? bounds : nil }
        switch style {
        case .large:
            let split: CGFloat = 38
            return part == .action
                ? NSRect(x: 0, y: 0, width: bounds.width, height: split)
                : NSRect(x: 0, y: split, width: bounds.width, height: bounds.height - split)
        case .small, .check:
            let arrowStart = bounds.width - Self.arrowWidth - 6
            return part == .action
                ? NSRect(x: 0, y: 0, width: arrowStart, height: bounds.height)
                : NSRect(x: arrowStart, y: 0, width: bounds.width - arrowStart, height: bounds.height)
        }
    }

    private func drawLarge(_ textColor: NSColor) {
        let size = Metrics.ribbonLargeIcon
        drawIcon(in: NSRect(x: (bounds.width - size) / 2, y: 4, width: size, height: size), pointSize: 22)
        let centers: [CGFloat] = [46.5, 61]
        for (index, line) in lines.prefix(2).enumerated() {
            let width = Self.textWidth(line)
            let inlineArrow = hasMenu && index == lines.count - 1 && lines.count > 1
            let total = width + (inlineArrow ? Self.arrowWidth + 2 : 0)
            let x = (bounds.width - total) / 2
            drawText(line, at: NSPoint(x: x, y: centers[index]), color: textColor)
            if inlineArrow { drawArrow(at: NSPoint(x: x + width + 2 + Self.arrowWidth / 2, y: centers[index] + 1), color: textColor) }
        }
        if hasMenu && lines.count == 1 {
            drawArrow(at: NSPoint(x: bounds.midX, y: centers[1] + 1), color: textColor)
        }
    }

    private func drawSmall(_ textColor: NSColor) {
        let size = Metrics.ribbonSmallIcon
        drawIcon(in: NSRect(x: 3, y: (bounds.height - size) / 2, width: size, height: size), pointSize: 12)
        let text = lines.joined(separator: " ")
        drawText(text, at: NSPoint(x: 23, y: bounds.midY), color: textColor)
        if hasMenu {
            drawArrow(at: NSPoint(x: 23 + Self.textWidth(text) + 3 + Self.arrowWidth / 2, y: bounds.midY + 1), color: textColor)
        }
    }

    private func drawCheck(_ textColor: NSColor) {
        let cell = NSButtonCell()
        cell.setButtonType(.switch)
        cell.title = ""
        cell.state = isChecked ? .on : .off
        cell.isEnabled = isEnabled
        cell.draw(withFrame: NSRect(x: 3, y: (bounds.height - 16) / 2, width: 16, height: 16), in: self)
        drawText(lines.joined(separator: " "), at: NSPoint(x: 22, y: bounds.midY), color: textColor)
    }

    private func drawIcon(in rect: NSRect, pointSize: CGFloat) {
        guard let symbolName else { return }
        let color = isEnabled ? (iconColor ?? Theme.ribbonText) : Theme.textSecondary
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return }
        let fitted = NSRect(x: rect.midX - image.size.width / 2, y: rect.midY - image.size.height / 2,
                            width: image.size.width, height: image.size.height)
        image.draw(in: fitted, from: .zero, operation: .sourceOver, fraction: isEnabled ? 1 : 0.6,
                   respectFlipped: true, hints: nil)
    }

    /// Draws `text` with its left edge at `point.x`, vertically centered on `point.y`.
    private func drawText(_ text: String, at point: NSPoint, color: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: Self.font, .foregroundColor: color]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(at: NSPoint(x: point.x, y: point.y - size.height / 2), withAttributes: attributes)
    }

    private func drawArrow(at center: NSPoint, color: NSColor) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: center.x - 3, y: center.y - 1.5))
        path.line(to: NSPoint(x: center.x, y: center.y + 1.5))
        path.line(to: NSPoint(x: center.x + 3, y: center.y - 1.5))
        path.close()
        color.setFill()
        path.fill()
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        // With .activeInActiveApp, hover also appears in the panel of a folded group, a separate window.
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hoverPart = part(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        hoverPart = part(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        hoverPart = nil
    }

    private func part(at point: NSPoint) -> Part? {
        guard bounds.contains(point) else { return nil }
        if !isSplit { return action == nil ? .menu : .action }
        return rect(of: .menu)?.contains(point) == true ? .menu : .action
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, let part = part(at: convert(event.locationInWindow, from: nil)) else { return }
        if part == .menu {
            showMenu()
            return
        }
        pressedPart = .action
        var inside = true
        while let next = window?.nextEvent(matching: [.leftMouseUp, .leftMouseDragged]) {
            inside = bounds.contains(convert(next.locationInWindow, from: nil))
            pressedPart = inside ? .action : nil
            if next.type == .leftMouseUp { break }
        }
        pressedPart = nil
        if inside { perform() }
    }

    private func perform() {
        guard let action, let target else { return }
        NSApp.sendAction(action, to: target, from: self)
        onUsed?()
    }

    private func showMenu() {
        if let dropDown {
            dropDown()
            return
        }
        guard let menu = menuProvider?() else { return }
        applyTargetState(to: menu)
        pressedPart = .menu
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height + 2), in: self)
        pressedPart = nil
        hoverPart = nil
        onUsed?()
    }

    // Items sent to this button's target take their state from it, as the button does. Menu validation would
    // apply the menu bar's rule, which turns file commands off while a text field such as the search box has focus.
    private func applyTargetState(to menu: NSMenu) {
        guard let target else { return }
        menu.autoenablesItems = false
        for item in menu.items {
            guard let action = item.action, (item.target as AnyObject?) === target else { continue }
            let state = target.ribbonState(of: action)
            item.isEnabled = state.isEnabled
            if let checked = state.isChecked { item.state = checked ? .on : .off }
        }
    }

    // MARK: Accessibility

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        style == .check ? .checkBox : (action == nil ? .popUpButton : .button)
    }

    override func accessibilityLabel() -> String? {
        lines.joined(separator: " ")
    }

    override func accessibilityValue() -> Any? {
        style == .check ? (isChecked ? 1 : 0) : nil
    }

    override func isAccessibilityEnabled() -> Bool {
        isEnabled
    }

    override func accessibilityPerformPress() -> Bool {
        guard isEnabled else { return false }
        if action != nil { perform() } else { showMenu() }
        return true
    }

    override func accessibilityPerformShowMenu() -> Bool {
        guard isEnabled, hasMenu else { return false }
        showMenu()
        return true
    }
}
