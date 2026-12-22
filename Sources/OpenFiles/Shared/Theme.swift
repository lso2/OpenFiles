// Theme.swift
// Dark and light colors for the Explorer window and the QuickPane pane.
// Exists to define one palette for every view, updated live with the macOS appearance.
// Defines: Theme
// Notes: docs/notes/app/Sources/OpenFiles/Shared/Theme.swift.md
import AppKit

enum Theme {
    // QuickPane Themes/Theme.Dark.xaml and Themes/Theme.Light.xaml.
    static let sidebarBackground = adaptive(dark: 0x1E1E1E, light: 0xF3F3F3)
    static let textPrimary = adaptive(dark: 0xEDEDED, light: 0x1A1A1A)
    static let textSecondary = adaptive(dark: 0x9B9B9B, light: 0x6A6A6A)
    static let separator = adaptive(dark: 0x3A3A3A, light: 0xD0D0D0)
    static let chevron = adaptive(dark: 0x8A8A8A, light: 0x707070)
    static let fieldBorder = adaptive(dark: 0x545454, light: 0xA0A0A0)

    // Measured from the Windows 10 dark reference screenshot.
    static let fileListBackground = adaptive(dark: 0x202020, light: 0xFFFFFF)
    static let navRowBackground = adaptive(dark: 0x191919, light: 0xFFFFFF)
    static let headerDivider = adaptive(dark: 0x626262, light: 0xE5E5E5)
    static let sortArrow = adaptive(dark: 0xB7B7B7, light: 0x606060)
    static let placeholderText = adaptive(dark: 0x7F7F7F, light: 0x6D6D6D)

    // Ribbon: dark values measured from the reference screenshot; light values set to fit the light palette above.
    static let ribbonTabStrip = adaptive(dark: 0x000000, light: 0xFFFFFF)
    static let ribbonBackground = adaptive(dark: 0x202020, light: 0xF5F6F7)
    static let ribbonEdge = adaptive(dark: 0x2B2B2B, light: 0xDADBDC)
    static let ribbonGroupSeparator = adaptive(dark: 0x404040, light: 0xE2E3E4)
    static let ribbonText = adaptive(dark: 0xFFFFFF, light: 0x1A1A1A)
    static let ribbonGroupLabel = adaptive(dark: 0xD6D6D6, light: 0x5A5A5A)
    static let fileTabFill = adaptive(dark: 0x545454, light: 0x1979CA)
    static let fileTabHover = adaptive(dark: 0x6A6A6A, light: 0x2B88D8)

    // These track the macOS accent, the counterpart of QuickPane's swap to the live system accent.
    static var accent: NSColor { .controlAccentColor }
    static var hoverFill: NSColor { accent.withAlphaComponent(0x26 / 255.0) }
    static var activeFill: NSColor { accent.withAlphaComponent(0x33 / 255.0) }

    private static func adaptive(dark: UInt32, light: UInt32) -> NSColor {
        NSColor(name: nil) { @Sendable appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? srgb(dark) : srgb(light)
        }
    }

    nonisolated private static func srgb(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1)
    }
}
