// ChevronView.swift
// The pane's expand and collapse chevron: points right when closed, down when open, and reports clicks.
// Exists to draw QuickPane's chevron (Segoe MDL2 E76C, 10 pt) for group headers, section headers, and folder rows.
// Defines: ChevronView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/ChevronView.swift.md
import AppKit

final class ChevronView: NSView {
    var onClick: (() -> Void)?
    var expanded = false {
        didSet { imageView.image = Self.image(expanded: expanded) }
    }
    private let imageView = NSImageView()

    init(expanded: Bool) {
        self.expanded = expanded
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentTintColor = Theme.chevron
        imageView.image = Self.image(expanded: expanded)
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // The press is passed to the row or header under the chevron too, and a drag started on the chevron drags the row.
    override func mouseDown(with event: NSEvent) {
        nextResponder?.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }

    private static func image(expanded: Bool) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: Metrics.chevronPointSize, weight: .semibold)
        return NSImage(systemSymbolName: expanded ? "chevron.down" : "chevron.right",
                       accessibilityDescription: expanded ? "Collapse" : "Expand")?
            .withSymbolConfiguration(config)
    }
}
