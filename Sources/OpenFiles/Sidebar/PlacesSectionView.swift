// PlacesSectionView.swift
// The Places section: Home, Desktop, Documents, Downloads, Music, Pictures, and Movies, each expandable into its folders.
// Exists to give the pane the spec's Places section between the groups and This Mac.
// Defines: PlacesSectionView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/PlacesSectionView.swift.md
import AppKit

final class PlacesSectionView: NSView {
    private static let expandKey = "section:places"
    private let header: SectionHeaderView
    private let stack = NSStackView()
    private let places = NSStackView()

    /// Home, then the user folders in the spec's order.
    static var folders: [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let kinds: [FileManager.SearchPathDirectory] = [.desktopDirectory, .documentDirectory, .downloadsDirectory,
                                                       .musicDirectory, .picturesDirectory, .moviesDirectory]
        return [home] + kinds.compactMap { fm.urls(for: $0, in: .userDomainMask).first }
    }

    init(actions: SidebarActions) {
        let expanded = UiStateStore.shared.flag(Self.expandKey, default: true)
        header = SectionHeaderView(title: "Places", expanded: expanded)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        header.onToggle = { [weak self] in self?.toggle() }
        for view in [stack, places] {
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
        add(places, to: stack)
        for url in Self.folders {
            let exists = FileManager.default.fileExists(atPath: url.path)
            add(SidebarTreeNode(
                title: FileManager.default.displayName(atPath: url.path), url: url, link: nil,
                icon: IconCache.icon(forPath: url.path), level: 0, isFolder: true, exists: exists,
                actions: actions), to: places)
        }
        places.isHidden = !expanded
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
        let expanded = places.isHidden
        places.isHidden = !expanded
        header.setExpanded(expanded)
        UiStateStore.shared.setFlag(Self.expandKey, expanded)
    }
}
