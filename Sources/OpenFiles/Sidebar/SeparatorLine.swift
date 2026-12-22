// SeparatorLine.swift
// A 1-point rule across the pane with 8-point side margins and an optional margin above and below.
// Exists to draw QuickPane's separators (SidebarControl.xaml header rule, UiHelpers.MakeSeparator).
// Defines: SeparatorLine
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SeparatorLine.swift.md
import AppKit

final class SeparatorLine: NSView {
    private let verticalMargin: CGFloat

    init(verticalMargin: CGFloat) {
        self.verticalMargin = verticalMargin
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: verticalMargin * 2 + 1).isActive = true
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.separator.setFill()
        NSRect(x: 8, y: verticalMargin, width: max(0, bounds.width - 16), height: 1).fill()
    }
}
