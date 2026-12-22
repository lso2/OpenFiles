// RibbonTabStrip.swift
// The ribbon's top row: tabs from the left edge, and the button that minimizes or expands the ribbon at the right.
// Exists to place the tabs and the minimize button the way Explorer's tab row does.
// Defines: RibbonTabStrip
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonTabStrip.swift.md
import AppKit

final class RibbonTabStrip: NSView {
    let minimizeButton = NavButton(symbol: "chevron.up", label: "Minimize the Ribbon (⌥⌘T)", pointSize: 10)
    private(set) var tabs: [RibbonTabButton] = []

    init() {
        super.init(frame: .zero)
        addSubview(minimizeButton)
        NSLayoutConstraint.activate([
            minimizeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            minimizeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            minimizeButton.widthAnchor.constraint(equalToConstant: 22),
            minimizeButton.heightAnchor.constraint(equalToConstant: 19),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var isFlipped: Bool {
        true
    }

    func setTabs(_ tabs: [RibbonTabButton]) {
        for tab in self.tabs where !tabs.contains(where: { $0 === tab }) {
            tab.removeFromSuperview()
        }
        self.tabs = tabs
        for tab in tabs where tab.superview !== self {
            addSubview(tab)
        }
        placeTabs()
    }

    func showMinimized(_ minimized: Bool) {
        minimizeButton.setSymbol(minimized ? "chevron.down" : "chevron.up",
                                 label: minimized ? "Expand the Ribbon (⌥⌘T)" : "Minimize the Ribbon (⌥⌘T)",
                                 pointSize: 10)
    }

    override func layout() {
        super.layout()
        placeTabs()
    }

    // setTabs also runs this, for callers that read a tab's frame before the next layout pass.
    private func placeTabs() {
        var x: CGFloat = 0
        for tab in tabs {
            tab.frame = NSRect(x: x, y: 0, width: tab.intrinsicContentSize.width, height: Metrics.ribbonTabStripHeight)
            x += tab.frame.width
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.ribbonTabStrip.setFill()
        bounds.fill()
    }
}
