// SidebarHeaderView.swift
// The pane's title row: QuickPane logo, the QuickPane title, and the collapse chevron.
// Exists to reproduce the header in SidebarControl.xaml (margins 10,8,6,6, 16-point logo, 13-point semibold title).
// Defines: SidebarHeaderView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/SidebarHeaderView.swift.md
import AppKit

final class SidebarHeaderView: NSView {
    var onToggle: (() -> Void)?
    private let logo = NSImageView()
    private let title = NSTextField(labelWithString: "QuickPane")
    private let toggle = NavButton(symbol: "chevron.left", label: "Collapse", pointSize: 11)
    private var expandedPosition: NSLayoutConstraint!
    private var collapsedPosition: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        logo.image = Bundle.main.image(forResource: "QuickPaneLogo")
        title.font = .systemFont(ofSize: Metrics.paneTitleFontSize, weight: .semibold)
        title.textColor = Theme.textPrimary
        toggle.contentTintColor = Theme.textSecondary
        toggle.alphaValue = 0.6
        toggle.target = self
        toggle.action = #selector(toggleClicked(_:))
        for view in [logo, title, toggle] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        expandedPosition = toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6)
        collapsedPosition = toggle.centerXAnchor.constraint(equalTo: centerXAnchor)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 36),
            toggle.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            toggle.widthAnchor.constraint(equalToConstant: 22),
            toggle.heightAnchor.constraint(equalToConstant: 22),
            expandedPosition,
            logo.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            logo.centerYAnchor.constraint(equalTo: toggle.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 16),
            logo.heightAnchor.constraint(equalToConstant: 16),
            title.leadingAnchor.constraint(equalTo: logo.trailingAnchor, constant: 8),
            title.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -4),
            title.centerYAnchor.constraint(equalTo: toggle.centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func setCollapsed(_ collapsed: Bool) {
        logo.isHidden = collapsed
        title.isHidden = collapsed
        expandedPosition.isActive = !collapsed
        collapsedPosition.isActive = collapsed
        let symbol = collapsed ? "chevron.right" : "chevron.left"
        toggle.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 11, weight: .regular))
        toggle.toolTip = collapsed ? "Expand" : "Collapse"
    }

    @objc private func toggleClicked(_ sender: Any?) {
        onToggle?()
    }
}
