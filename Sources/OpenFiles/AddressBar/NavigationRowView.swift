// NavigationRowView.swift
// The row under the ribbon: Back, Forward, recent locations, Up, the address bar, and the search box.
// Exists to place Explorer's navigation controls in Explorer's order and spacing.
// Defines: NavigationRowView
// Notes: docs/notes/app/Sources/OpenFiles/AddressBar/NavigationRowView.swift.md
import AppKit

final class NavigationRowView: NSView {
    let backButton = NavButton(symbol: "arrow.left", label: "Back")
    let forwardButton = NavButton(symbol: "arrow.right", label: "Forward")
    let recentButton = NavButton(symbol: "chevron.down", label: "Recent locations", pointSize: 9)
    let upButton = NavButton(symbol: "arrow.up", label: "Up")
    let breadcrumb = BreadcrumbView()
    let searchBox = SearchBoxView()
    private let searchGrip = ResizeGrip()
    private var searchWidth: NSLayoutConstraint!
    /// The address bar keeps this width while the search box is dragged wider.
    private static let addressMinWidth: CGFloat = 160

    init() {
        super.init(frame: .zero)
        for view in [breadcrumb, searchBox, searchGrip] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        for view in [backButton, forwardButton, recentButton, upButton, breadcrumb, searchGrip, searchBox] as [NSView] {
            addSubview(view)
        }
        backButton.isEnabled = false
        forwardButton.isEnabled = false
        let size = Metrics.navButtonSize
        // In a narrow window the search box gives way first, down to its minimum, and then the address bar.
        searchWidth = searchBox.widthAnchor.constraint(equalToConstant: Metrics.searchDefaultWidth)
        searchWidth.priority = NSLayoutConstraint.Priority(749)
        let addressMin = breadcrumb.widthAnchor.constraint(greaterThanOrEqualToConstant: Self.addressMinWidth)
        addressMin.priority = .defaultHigh
        NSLayoutConstraint.activate([
            backButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            forwardButton.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 2),
            recentButton.leadingAnchor.constraint(equalTo: forwardButton.trailingAnchor),
            upButton.leadingAnchor.constraint(equalTo: recentButton.trailingAnchor, constant: 2),
            breadcrumb.leadingAnchor.constraint(equalTo: upButton.trailingAnchor, constant: 6),
            searchGrip.leadingAnchor.constraint(equalTo: breadcrumb.trailingAnchor),
            searchGrip.widthAnchor.constraint(equalToConstant: Metrics.addressSearchGap),
            searchBox.leadingAnchor.constraint(equalTo: searchGrip.trailingAnchor),
            searchBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            searchWidth,
            searchBox.widthAnchor.constraint(greaterThanOrEqualToConstant: Metrics.searchMinWidth),
            addressMin,

            backButton.widthAnchor.constraint(equalToConstant: size),
            forwardButton.widthAnchor.constraint(equalToConstant: size),
            recentButton.widthAnchor.constraint(equalToConstant: 16),
            upButton.widthAnchor.constraint(equalToConstant: size),
            backButton.heightAnchor.constraint(equalToConstant: size),
            forwardButton.heightAnchor.constraint(equalToConstant: size),
            recentButton.heightAnchor.constraint(equalToConstant: size),
            upButton.heightAnchor.constraint(equalToConstant: size),
            breadcrumb.heightAnchor.constraint(equalToConstant: Metrics.addressHeight),
            searchBox.heightAnchor.constraint(equalToConstant: Metrics.addressHeight),
            searchGrip.heightAnchor.constraint(equalToConstant: Metrics.addressHeight),

            backButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            forwardButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            recentButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            upButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            breadcrumb.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchBox.centerYAnchor.constraint(equalTo: centerYAnchor),
            searchGrip.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        searchGrip.onDrag = { [weak self] delta in self?.dragSearchEdge(by: delta) }
        searchGrip.onDragEnd = { [weak self] in self?.saveSearchWidth() }
        applySearchWidth()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func applySearchWidth() {
        searchWidth.constant = max(Metrics.searchMinWidth, CGFloat(SettingsStore.shared.current.searchWidth))
    }

    // Dragging left widens the search box, up to the width that leaves the address bar its minimum.
    private func dragSearchEdge(by delta: CGFloat) {
        let widest = bounds.width - 8 - searchBox.frame.minX + breadcrumb.frame.width - Self.addressMinWidth
        searchWidth.constant = min(max(searchBox.frame.width - delta, Metrics.searchMinWidth), max(widest, Metrics.searchMinWidth))
    }

    private func saveSearchWidth() {
        let width = Double(searchWidth.constant)
        SettingsStore.shared.update { $0.searchWidth = width }
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.navRowBackground.setFill()
        bounds.fill()
    }
}
