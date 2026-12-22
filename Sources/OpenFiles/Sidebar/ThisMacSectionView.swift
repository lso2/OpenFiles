// ThisMacSectionView.swift
// The This Mac section: every mounted volume, each expandable into its folder tree.
// Exists as the Mac counterpart of QuickPane's This PC section (ComputerSection.xaml.cs).
// Defines: ThisMacSectionView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/ThisMacSectionView.swift.md
import AppKit

final class ThisMacSectionView: NSView {
    private static let expandKey = "section:thismac"
    private let header: SectionHeaderView
    private let stack = NSStackView()
    private let volumes = NSStackView()

    init(actions: SidebarActions) {
        let expanded = UiStateStore.shared.flag(Self.expandKey, default: true)
        header = SectionHeaderView(title: "This Mac", expanded: expanded)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        header.onToggle = { [weak self] in self?.toggle() }
        for view in [stack, volumes] {
            view.orientation = .vertical
            view.spacing = 0
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        add(header, to: stack)
        add(volumes, to: stack)
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeLocalizedNameKey], options: [.skipHiddenVolumes]) ?? []
        for url in urls {
            add(SidebarTreeNode(
                title: FileManager.default.displayName(atPath: url.path), url: url, link: nil,
                icon: IconCache.icon(forPath: url.path), level: 0, isFolder: true, exists: true,
                actions: actions), to: volumes)
        }
        volumes.isHidden = !expanded
    }

    required init?(coder: NSCoder) {
        return nil
    }

    private func add(_ view: NSView, to parent: NSStackView) {
        parent.addArrangedSubview(view)
        view.leadingAnchor.constraint(equalTo: parent.leadingAnchor).isActive = true
        view.trailingAnchor.constraint(equalTo: parent.trailingAnchor).isActive = true
    }

    private func toggle() {
        let expanded = volumes.isHidden
        volumes.isHidden = !expanded
        header.setExpanded(expanded)
        UiStateStore.shared.setFlag(Self.expandKey, expanded)
    }
}
