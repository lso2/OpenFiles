// Metrics.swift
// Sizes and font sizes for the Explorer window and the QuickPane pane, in points.
// Exists to collect the layout numbers taken from QuickPane's XAML and the reference screenshot in one place.
// Defines: Metrics
// Notes: docs/notes/app/Sources/OpenFiles/Shared/Metrics.swift.md
import AppKit

enum Metrics {
    // QuickPane XAML, where 1 WPF unit maps to 1 point.
    static let sidebarDefaultWidth: CGFloat = 220
    static let sidebarMinWidth: CGFloat = 160
    static let sidebarMaxWidth: CGFloat = 400
    static let sidebarCollapsedWidth: CGFloat = 24
    static let sidebarRowHeight: CGFloat = 24
    static let sidebarIndent: CGFloat = 14
    static let sidebarFontSize: CGFloat = 12
    static let sectionHeaderFontSize: CGFloat = 11
    static let paneTitleFontSize: CGFloat = 13
    static let tabFontSize: CGFloat = 12
    static let chevronPointSize: CGFloat = 8
    static let resizeGripWidth: CGFloat = 6

    // Windows 10 Explorer, measured at 150% scaling and converted to points.
    static let navRowHeight: CGFloat = 32
    static let navButtonSize: CGFloat = 26
    static let addressHeight: CGFloat = 23
    static let headerHeight: CGFloat = 29
    static let fileRowHeight: CGFloat = 22
    static let fileFontSize: CGFloat = 13
    static let headerFontSize: CGFloat = 12
    static let statusBarHeight: CGFloat = 22
    static let statusFontSize: CGFloat = 12

    // Windows 10 ribbon and search box, measured at 150% scaling and converted to points.
    static let ribbonTabStripHeight: CGFloat = 23
    static let ribbonBodyHeight: CGFloat = 92
    static let ribbonFontSize: CGFloat = 12
    static let ribbonLargeIcon: CGFloat = 32
    static let ribbonSmallIcon: CGFloat = 16
    static let ribbonSmallRowHeight: CGFloat = 21
    static let searchDefaultWidth: CGFloat = 214
    static let searchMinWidth: CGFloat = 120
    static let addressSearchGap: CGFloat = 8
}
