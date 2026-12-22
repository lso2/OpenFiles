// GroupHeaderDropZone.swift
// Wraps a group's header: dropped files are pinned, and pane drags of pins, tabs, and groups land on that group.
// Exists to reproduce GroupSection.xaml.cs OnGroupDrop, EnableGroupDrop, and OnTabBarDrop for a group's header.
// Defines: GroupHeaderDropZone
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/GroupHeaderDropZone.swift.md
import AppKit

final class GroupHeaderDropZone: NSView {
    /// Where a drag over the header would land.
    private enum Landing {
        case files([URL])
        case pin(PinPlace)
        case tab(from: PinnedGroup, tab: PinnedTab, index: Int, lineIndex: Int)
        case groupBefore(PinnedGroup)
        case groupAfter(PinnedGroup)
        case merge(PinnedGroup)
    }

    private let group: PinnedGroup
    private let header: NSView
    private let onPinFiles: ([URL]) -> Void
    private var line: DropLineView?
    private var highlighted = false {
        didSet { needsDisplay = true }
    }

    init(wrapping header: NSView, group: PinnedGroup, onPinFiles: @escaping ([URL]) -> Void) {
        self.group = group
        self.header = header
        self.onPinFiles = onPinFiles
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        header.translatesAutoresizingMaskIntoConstraints = false
        addSubview(header)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        line = DropLineView.attach(to: self)
        registerForDraggedTypes([.fileURL, .paneItem])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard highlighted else { return }
        Theme.activeFill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).fill()
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        show(landing(for: sender), info: sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        show(landing(for: sender), info: sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        clear()
    }

    override func draggingEnded(_ sender: any NSDraggingInfo) {
        clear()
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let landing = landing(for: sender)
        clear()
        guard let landing else { return false }
        let store = GroupStore.shared
        let window = self.window
        let group = self.group
        switch landing {
        case .files(let urls):
            onPinFiles(urls)
        case .pin(let place):
            GroupMenu.run("Move pin", group, window) { try store.movePin(place.pin, toGroup: group) }
        case .tab(let source, let tab, let index, _):
            GroupMenu.run("Move tab", group, window) { try store.placeTab(tab, from: source, into: group, at: index) }
        case .groupBefore(let dragged):
            let position = position(excluding: dragged)
            GroupMenu.run("Move group", dragged, window) { try store.placeGroup(dragged, at: position) }
        case .groupAfter(let dragged):
            let position = position(excluding: dragged) + 1
            GroupMenu.run("Move group", dragged, window) { try store.placeGroup(dragged, at: position) }
        case .merge(let dragged):
            GroupMenu.run("Merge groups", dragged, window) { try store.mergeGroup(dragged, into: group) }
        }
        return true
    }

    // MARK: Landing

    private func landing(for info: any NSDraggingInfo) -> Landing? {
        let store = GroupStore.shared
        guard let item = PaneDragItem(pasteboard: info.draggingPasteboard) else {
            return DropRules.fileURLs(from: info).map { .files($0) }
        }
        let point = convert(info.draggingLocation, from: nil)
        switch item {
        case .pin(let link):
            return store.pinPlace(link: link).map { .pin($0) }
        case .tab(let folder):
            guard let found = store.tabPlace(folder: folder), found.tab.folder != found.group.folder else { return nil }
            var lineIndex = group.tabs.count
            if let row = header as? TabRowView { lineIndex = row.tabIndex(at: row.convert(point, from: self)) }
            // The dragged tab's old place is taken out first. A tab moved right in its own group is placed one index earlier.
            var index = lineIndex
            if found.group.folder == group.folder,
               let old = group.tabs.firstIndex(where: { $0.folder == found.tab.folder }), old < index {
                index -= 1
            }
            return .tab(from: found.group, tab: found.tab, index: index, lineIndex: lineIndex)
        case .group(let folder):
            guard let dragged = store.group(folder: folder), dragged.folder != group.folder else { return nil }
            // Top third inserts before, bottom third after, and the middle merges, as in EnableGroupDrop.
            let third = bounds.height / 3
            if point.y > bounds.height - third { return .groupBefore(dragged) }
            if point.y < third { return .groupAfter(dragged) }
            return .merge(dragged)
        }
    }

    private func show(_ landing: Landing?, info: any NSDraggingInfo) -> NSDragOperation {
        line?.hide()
        highlighted = false
        guard let landing else { return [] }
        switch landing {
        case .files:
            highlighted = true
            let mask = info.draggingSourceOperationMask
            // QuickPane shows a pin drop as a link; a source that allows no link is offered copy or generic.
            return mask.contains(.link) ? .link : (mask.contains(.copy) ? .copy : .generic)
        case .tab(_, _, _, let lineIndex):
            if let row = header as? TabRowView {
                line?.showVertical(at: row.convert(NSPoint(x: row.lineX(forTabIndex: lineIndex), y: 0), to: self).x)
            } else {
                highlighted = true
            }
        case .groupBefore:
            line?.showHorizontal(at: bounds.height - 1)
        case .groupAfter:
            line?.showHorizontal(at: 1)
        case .pin, .merge:
            highlighted = true
        }
        return .move
    }

    /// This group's position among the groups with `dragged` taken out.
    private func position(excluding dragged: PinnedGroup) -> Int {
        let others = GroupStore.shared.groups.filter { $0.folder != dragged.folder }
        return others.firstIndex { $0.folder == group.folder } ?? others.count
    }

    private func clear() {
        line?.hide()
        highlighted = false
    }
}
