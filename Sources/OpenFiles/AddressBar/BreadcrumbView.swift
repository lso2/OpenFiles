// BreadcrumbView.swift
// Explorer's address bar: clickable path segments, subfolder menus on the chevrons, and a typing mode.
// Exists to give the address bar Windows 10 Explorer's breadcrumb segments, chevron menus, and typing mode.
// Defines: BreadcrumbView
// Notes: docs/notes/app/Sources/OpenFiles/AddressBar/BreadcrumbView.swift.md
import AppKit

final class BreadcrumbView: NSView, NSTextFieldDelegate {
    var onNavigate: ((URL) -> Void)?
    var onTypedPath: ((URL) -> Void)?
    /// Called with the command for a word typed alone in the address bar, such as cmd (AddressCommand).
    var onCommand: ((AddressCommand) -> Void)?
    var onRefresh: (() -> Void)?

    private let icon = NSImageView()
    private let clip = NSView()
    private let segments = NSStackView()
    private let field = NSTextField()
    private let refreshButton = NavButton(symbol: "arrow.clockwise", label: "Refresh", pointSize: 11)
    private var segmentTargets: [NSButton: URL] = [:]
    private var chevronTargets: [NSButton: URL] = [:]
    private var folder = URL(fileURLWithPath: "/")
    private var editing = false

    init() {
        super.init(frame: .zero)
        for view in [icon, clip, field, refreshButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        clip.wantsLayer = true
        clip.layer?.masksToBounds = true
        segments.orientation = .horizontal
        segments.spacing = 0
        segments.translatesAutoresizingMaskIntoConstraints = false
        clip.addSubview(segments)

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 12)
        field.textColor = Theme.textPrimary
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.isHidden = true
        field.delegate = self

        refreshButton.target = self
        refreshButton.action = #selector(refreshClicked(_:))

        // When the path is wider than the bar, the low-priority leading pin gives way and the end stays visible.
        let preferLeading = segments.leadingAnchor.constraint(equalTo: clip.leadingAnchor)
        preferLeading.priority = .defaultLow
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),

            clip.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 2),
            clip.trailingAnchor.constraint(equalTo: refreshButton.leadingAnchor, constant: -4),
            clip.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            clip.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            segments.centerYAnchor.constraint(equalTo: clip.centerYAnchor),
            segments.trailingAnchor.constraint(lessThanOrEqualTo: clip.trailingAnchor),
            preferLeading,

            field.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
            field.trailingAnchor.constraint(equalTo: refreshButton.leadingAnchor, constant: -4),
            field.centerYAnchor.constraint(equalTo: centerYAnchor),

            refreshButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            refreshButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            refreshButton.widthAnchor.constraint(equalToConstant: 22),
            refreshButton.heightAnchor.constraint(equalToConstant: 19),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.navRowBackground.setFill()
        bounds.fill()
        Theme.fieldBorder.setStroke()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        border.stroke()
    }

    // MARK: Breadcrumb

    func show(_ folder: URL) {
        self.folder = folder
        icon.image = IconCache.icon(forPath: folder.path)
        for view in segments.arrangedSubviews {
            segments.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        segmentTargets.removeAll()
        chevronTargets.removeAll()
        segments.addArrangedSubview(makeChevron(listing: nil))
        for url in Self.chain(for: folder) {
            segments.addArrangedSubview(makeSegment(for: url))
            segments.addArrangedSubview(makeChevron(listing: url))
        }
        endEditing()
    }

    /// Explorer's address bar during a search: a magnifier and "Search Results in <folder>". Typing a path still works.
    func showSearch(in folder: URL) {
        self.folder = folder
        icon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: "Search")
        for view in segments.arrangedSubviews {
            segments.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        segmentTargets.removeAll()
        chevronTargets.removeAll()
        let label = NSTextField(labelWithString: "Search Results in \(FileManager.default.displayName(atPath: folder.path))")
        label.font = .systemFont(ofSize: 12)
        label.textColor = Theme.textPrimary
        segments.addArrangedSubview(makeChevron(listing: nil))
        segments.addArrangedSubview(label)
        endEditing()
    }

    /// Folder URLs from the volume root down to `folder`.
    static func chain(for folder: URL) -> [URL] {
        let path = folder.path
        let volumePath = (try? folder.resourceValues(forKeys: [.volumeURLKey]))?.volume?.path ?? "/"
        let rootPath = (volumePath != "/" && path.hasPrefix(volumePath)) ? volumePath : "/"
        var result = [URL(fileURLWithPath: rootPath, isDirectory: true)]
        var current = rootPath
        for part in path.dropFirst(rootPath.count).split(separator: "/") {
            current = (current as NSString).appendingPathComponent(String(part))
            result.append(URL(fileURLWithPath: current, isDirectory: true))
        }
        return result
    }

    private func makeSegment(for url: URL) -> NSButton {
        let button = NavButton(title: FileManager.default.displayName(atPath: url.path), fontSize: 12)
        button.target = self
        button.action = #selector(segmentClicked(_:))
        button.heightAnchor.constraint(equalToConstant: 19).isActive = true
        segmentTargets[button] = url
        return button
    }

    // A chevron with no folder lists the mounted volumes, like the chevron after Explorer's location icon.
    private func makeChevron(listing folder: URL?) -> NSButton {
        let button = NavButton(symbol: "chevron.right", label: "Show subfolders", pointSize: 8)
        button.target = self
        button.action = #selector(chevronClicked(_:))
        button.widthAnchor.constraint(equalToConstant: 15).isActive = true
        button.heightAnchor.constraint(equalToConstant: 19).isActive = true
        if let folder { chevronTargets[button] = folder }
        return button
    }

    @objc private func segmentClicked(_ sender: NSButton) {
        guard let url = segmentTargets[sender] else { return }
        onNavigate?(url)
    }

    @objc private func chevronClicked(_ sender: NSButton) {
        let menu = NSMenu()
        if let parent = chevronTargets[sender] {
            do {
                for url in try SubfolderList.folders(in: parent) { menu.addItem(menuItem(for: url)) }
            } catch {
                let nsError = error as NSError
                let item = NSMenuItem(title: "\(nsError.domain) \(nsError.code): \(nsError.localizedDescription)",
                                      action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
        } else {
            let volumes = FileManager.default.mountedVolumeURLs(
                includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
            for url in volumes { menu.addItem(menuItem(for: url)) }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 2), in: sender)
    }

    private func menuItem(for url: URL) -> NSMenuItem {
        let item = NSMenuItem(title: FileManager.default.displayName(atPath: url.path),
                              action: #selector(menuFolderChosen(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = url
        item.image = IconCache.menuIcon(forPath: url.path)
        return item
    }

    @objc private func menuFolderChosen(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        onNavigate?(url)
    }

    @objc private func refreshClicked(_ sender: Any?) {
        onRefresh?()
    }

    // MARK: Typing mode

    override func mouseDown(with event: NSEvent) {
        beginEditing()
    }

    func beginEditing() {
        editing = true
        clip.isHidden = true
        field.isHidden = false
        field.stringValue = folder.path
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    private func endEditing() {
        editing = false
        field.isHidden = true
        clip.isHidden = false
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            // Commands are checked first. Typing ./cmd opens a subfolder named cmd.
            if let command = AddressCommand.command(for: field.stringValue) {
                endEditing()
                onCommand?(command)
                return true
            }
            let typed = (field.stringValue as NSString).expandingTildeInPath
            let url = typed.hasPrefix("/")
                ? URL(fileURLWithPath: typed)
                : folder.appendingPathComponent(typed)
            endEditing()
            onTypedPath?(url.standardizedFileURL)
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            endEditing()
            window?.makeFirstResponder(nil)
            return true
        }
        return false
    }

    // Leaving the field without Enter restores the breadcrumb, as in Explorer.
    func controlTextDidEndEditing(_ obj: Notification) {
        if editing { endEditing() }
    }
}
