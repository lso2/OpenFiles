// RibbonView.swift
// Explorer's ribbon: the tab strip and the commands of the selected tab, which can be minimized to the tab strip.
// Exists to handle tab switching, minimizing, and the drop-down of a minimized ribbon in one view.
// Defines: RibbonView, RibbonTab
// Notes: docs/notes/app/Sources/OpenFiles/Ribbon/RibbonView.swift.md
import AppKit

struct RibbonTab {
    let title: String
    let groups: [RibbonGroupView]
}

final class RibbonView: NSView {
    let strip = RibbonTabStrip()
    let body = RibbonBodyView()
    /// Builds the File tab's menu each time it opens.
    var fileMenuProvider: (() -> NSMenu?)?
    /// Called by the minimize button and by a double-click on a tab.
    var onToggleMinimized: (() -> Void)?
    private(set) var isMinimized = false

    private let fileTab = RibbonTabButton("File", style: .file)
    private var tabs: [RibbonTab] = []
    /// A tab shown after the others while it applies, such as Search during a search.
    private var contextTab: RibbonTab?
    private var tabButtons: [RibbonTabButton] = []
    private var selectedIndex = 0
    private let dropDown = RibbonDropDown()
    private var height: NSLayoutConstraint!
    private var bodyConstraints: [NSLayoutConstraint] = []
    private var hoverArea: NSTrackingArea?

    init() {
        super.init(frame: .zero)
        strip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(strip)
        height = heightAnchor.constraint(equalToConstant: Metrics.ribbonTabStripHeight + Metrics.ribbonBodyHeight)
        NSLayoutConstraint.activate([
            strip.topAnchor.constraint(equalTo: topAnchor),
            strip.leadingAnchor.constraint(equalTo: leadingAnchor),
            strip.trailingAnchor.constraint(equalTo: trailingAnchor),
            strip.heightAnchor.constraint(equalToConstant: Metrics.ribbonTabStripHeight),
            height,
        ])
        body.wantsLayer = true
        attachBody(to: self)
        fileTab.onClick = { [weak self] in self?.showFileMenu() }
        strip.minimizeButton.target = self
        strip.minimizeButton.action = #selector(minimizeClicked(_:))
        strip.setTabs([fileTab])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    // MARK: Tabs

    private var allTabs: [RibbonTab] {
        tabs + (contextTab.map { [$0] } ?? [])
    }

    var selectedTitle: String? {
        allTabs.indices.contains(selectedIndex) ? allTabs[selectedIndex].title : nil
    }

    /// Sets the tabs after File and selects the first.
    func setTabs(_ tabs: [RibbonTab]) {
        self.tabs = tabs
        selectedIndex = 0
        rebuildTabButtons()
    }

    /// Shows `tab` after the others and selects it; nil removes the shown one and selects the first tab.
    func setContextTab(_ tab: RibbonTab?) {
        let removing = tab == nil && contextTab != nil
        contextTab = tab
        if tab != nil {
            selectedIndex = tabs.count
        } else if removing {
            selectedIndex = 0
        }
        rebuildTabButtons()
    }

    var hasContextTab: Bool {
        contextTab != nil
    }

    private func rebuildTabButtons() {
        tabButtons = allTabs.enumerated().map { index, tab in
            let button = RibbonTabButton(tab.title, style: .plain)
            button.onClick = { [weak self] in self?.tabClicked(index) }
            button.onDoubleClick = { [weak self] in self?.onToggleMinimized?() }
            return button
        }
        strip.setTabs([fileTab] + tabButtons)
        showSelectedTab()
    }

    private func tabClicked(_ index: Int) {
        guard isMinimized else {
            selectedIndex = index
            showSelectedTab()
            return
        }
        if dropDown.isWatching && index == selectedIndex {
            closeDropDown()
            return
        }
        selectedIndex = index
        showSelectedTab()
        openDropDown()
    }

    private func showSelectedTab() {
        let groups = allTabs.indices.contains(selectedIndex) ? allTabs[selectedIndex].groups : []
        for button in groups.flatMap(\.buttons) {
            button.onUsed = { [weak self] in self?.commandUsed() }
        }
        body.show(groups)
        updateOpenTab()
        refreshStates()
    }

    /// Draws the selected tab open while its commands show, with the body's top line left out under it.
    private func updateOpenTab() {
        let bodyShowing = !isMinimized || dropDown.isWatching
        for (index, button) in tabButtons.enumerated() {
            button.isOpen = bodyShowing && index == selectedIndex
        }
        if bodyShowing, tabButtons.indices.contains(selectedIndex) {
            let frame = tabButtons[selectedIndex].frame
            body.openRange = (frame.minX + 1)...(frame.maxX - 1)
        } else {
            body.openRange = nil
        }
    }

    /// Reads every visible button's state from its target.
    func refreshStates() {
        for button in body.groups.flatMap(\.buttons) {
            button.validate()
        }
    }

    private func commandUsed() {
        closeDropDown()
        body.closePanels()
        refreshStates()
    }

    private func showFileMenu() {
        closeDropDown()
        guard let menu = fileMenuProvider?() else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: fileTab.bounds.height), in: fileTab)
    }

    // MARK: Minimize and drop-down

    @objc private func minimizeClicked(_ sender: Any?) {
        onToggleMinimized?()
    }

    /// Minimized, the ribbon is the tab strip alone, and a click on a tab shows that tab's commands over the window.
    func setMinimized(_ minimized: Bool) {
        guard minimized != isMinimized else { return }
        isMinimized = minimized
        closeDropDown()
        if minimized {
            body.closePanels()
            body.removeFromSuperview()
        } else {
            attachBody(to: self)
        }
        height.constant = Metrics.ribbonTabStripHeight + (minimized ? 0 : Metrics.ribbonBodyHeight)
        strip.showMinimized(minimized)
        updateOpenTab()
    }

    private func openDropDown() {
        guard let host = superview, let window else { return }
        attachBody(to: host)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowOffset = NSSize(width: 0, height: -3)
        shadow.shadowBlurRadius = 8
        body.shadow = shadow
        dropDown.watch(window, keep: [strip, body]) { [weak self] in self?.closeDropDown() }
        updateOpenTab()
        refreshStates()
    }

    func closeDropDown() {
        guard dropDown.isWatching else { return }
        dropDown.stop()
        body.closePanels()
        body.removeFromSuperview()
        body.shadow = nil
        updateOpenTab()
    }

    // The body is placed under the strip in this view, or in `host` over the window's other views for the drop-down.
    private func attachBody(to host: NSView) {
        NSLayoutConstraint.deactivate(bodyConstraints)
        body.removeFromSuperview()
        body.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(body)
        bodyConstraints = [
            body.topAnchor.constraint(equalTo: strip.bottomAnchor),
            body.leadingAnchor.constraint(equalTo: leadingAnchor),
            body.trailingAnchor.constraint(equalTo: trailingAnchor),
            body.heightAnchor.constraint(equalToConstant: Metrics.ribbonBodyHeight),
        ]
        NSLayoutConstraint.activate(bodyConstraints)
    }

    // MARK: Hover

    // With no notification for clipboard changes made in other apps, states are read again when the pointer enters.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        refreshStates()
    }
}
