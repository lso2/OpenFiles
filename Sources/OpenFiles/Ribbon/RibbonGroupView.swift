// RibbonGroupView.swift
// One labeled ribbon group, such as Clipboard: its button columns, the name underneath, and a line at the right edge.
// Exists to fold a group into one button, with its columns in a panel, when the window is too narrow.
// Defines: RibbonGroupView
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonGroupView.swift.md
import AppKit

final class RibbonGroupView: NSView, NSPopoverDelegate {
    let title: String
    private let columns: RibbonColumnsView
    /// Shown while the group is folded and its columns are hidden. Clicking it opens the columns in a panel.
    private let foldedButton: RibbonButton
    private var panel: NSPopover?
    private(set) var isFolded = false

    private static let labelFont = NSFont.systemFont(ofSize: Metrics.ribbonFontSize)
    /// Label center measured 82.7 points below the top of Explorer's ribbon body.
    private static let labelCenter: CGFloat = 82.5
    private static let labelPadding: CGFloat = 6

    /// `symbol` is the icon of the folded button.
    init(_ title: String, symbol: String, columns: [RibbonColumnsView.Column]) {
        self.title = title
        self.columns = RibbonColumnsView(columns)
        foldedButton = RibbonButton(.large, title: title, symbol: symbol, action: nil)
        super.init(frame: .zero)
        addSubview(self.columns)
        foldedButton.dropDown = { [weak self] in self?.openPanel() }
        foldedButton.refreshSize()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    var buttons: [RibbonButton] {
        columns.buttons
    }

    /// The width with every column showing, including the 1-point line at the right edge.
    var unfoldedWidth: CGFloat {
        max(columns.frame.width, Self.labelWidth(title) + Self.labelPadding * 2) + 1
    }

    var foldedWidth: CGFloat {
        foldedButton.frame.width + 8 + 1
    }

    func setFolded(_ folded: Bool) {
        guard folded != isFolded else { return }
        isFolded = folded
        closePanel()
        if folded {
            columns.removeFromSuperview()
            addSubview(foldedButton)
        } else {
            foldedButton.removeFromSuperview()
            addSubview(columns)
        }
        needsLayout = true
        needsDisplay = true
    }

    /// Lays the columns out again after a button changed size.
    func relayoutColumns() {
        columns.layoutColumns()
        needsLayout = true
    }

    func closePanel() {
        panel?.close()
    }

    override func layout() {
        super.layout()
        if isFolded {
            foldedButton.setFrameOrigin(NSPoint(x: 4, y: 2))
        } else if columns.superview === self {
            columns.setFrameOrigin(NSPoint(x: floor((bounds.width - 1 - columns.frame.width) / 2), y: 0))
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if !isFolded {
            Self.drawLabel(title, centeredIn: NSRect(x: 0, y: 0, width: bounds.width - 1, height: bounds.height))
        }
        Theme.ribbonGroupSeparator.setFill()
        NSRect(x: bounds.width - 1, y: 3, width: 1, height: 71).fill()
    }

    private static func labelWidth(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: labelFont]).width
    }

    fileprivate static func drawLabel(_ text: String, centeredIn rect: NSRect) {
        let attributes: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: Theme.ribbonGroupLabel]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(at: NSPoint(x: rect.minX + (rect.width - size.width) / 2, y: labelCenter - size.height / 2),
                                withAttributes: attributes)
    }

    // MARK: Panel of a folded group

    private func openPanel() {
        let content = GroupPanelView(title: title, columns: columns)
        let controller = NSViewController()
        controller.view = content
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = controller
        popover.delegate = self
        panel = popover
        popover.show(relativeTo: foldedButton.bounds, of: foldedButton, preferredEdge: .maxY)
    }

    func popoverDidClose(_ notification: Notification) {
        panel = nil
        columns.removeFromSuperview()
        if !isFolded {
            addSubview(columns)
            needsLayout = true
        }
    }
}

/// The panel of a folded group: its columns over the ribbon background, with the group name underneath.
private final class GroupPanelView: NSView {
    private let title: String

    init(title: String, columns: RibbonColumnsView) {
        self.title = title
        super.init(frame: NSRect(x: 0, y: 0, width: max(columns.frame.width, 60), height: Metrics.ribbonBodyHeight))
        addSubview(columns)
        columns.setFrameOrigin(NSPoint(x: floor((bounds.width - columns.frame.width) / 2), y: 0))
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.ribbonBackground.setFill()
        bounds.fill()
        RibbonGroupView.drawLabel(title, centeredIn: bounds)
    }
}
