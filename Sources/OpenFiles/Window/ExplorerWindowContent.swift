// ExplorerWindowContent.swift
// Lays out one Explorer window: ribbon and address row on top, QuickPane pane and details list below, status bar last.
// Exists to build the window's views and constraints apart from the navigation logic in the window controller.
// Defines: ExplorerWindowContent
// Notes: docs/notes/app/Sources/OpenFiles/Window/ExplorerWindowContent.swift.md
import AppKit

final class ExplorerWindowContent: NSView {
    let ribbon = RibbonView()
    let navRow = NavigationRowView()
    let sidebar = SidebarView()
    let fileList = FileListController()
    let statusBar = StatusBarView()
    private let grip = ResizeGrip()
    private var sidebarWidth: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        let fileView = fileList.scrollView
        for view in [ribbon, navRow, sidebar, fileView, statusBar, grip] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        sidebarWidth = sidebar.widthAnchor.constraint(equalToConstant: Metrics.sidebarDefaultWidth)
        NSLayoutConstraint.activate([
            ribbon.topAnchor.constraint(equalTo: topAnchor),
            ribbon.leadingAnchor.constraint(equalTo: leadingAnchor),
            ribbon.trailingAnchor.constraint(equalTo: trailingAnchor),

            navRow.topAnchor.constraint(equalTo: ribbon.bottomAnchor),
            navRow.leadingAnchor.constraint(equalTo: leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: Metrics.navRowHeight),

            sidebar.topAnchor.constraint(equalTo: navRow.bottomAnchor),
            sidebar.leadingAnchor.constraint(equalTo: leadingAnchor),
            sidebar.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            sidebarWidth,

            fileView.topAnchor.constraint(equalTo: navRow.bottomAnchor),
            fileView.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            fileView.trailingAnchor.constraint(equalTo: trailingAnchor),
            fileView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            statusBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: Metrics.statusBarHeight),

            grip.topAnchor.constraint(equalTo: sidebar.topAnchor),
            grip.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor),
            grip.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor),
            grip.widthAnchor.constraint(equalToConstant: Metrics.resizeGripWidth),
        ])
        grip.onDrag = { [weak self] delta in self?.dragSidebar(by: delta) }
        grip.onDragEnd = { [weak self] in self?.saveSidebarWidth() }
        sidebar.onToggleCollapse = { SettingsStore.shared.update { $0.sidebarCollapsed.toggle() } }
        ribbon.onToggleMinimized = { SettingsStore.shared.update { $0.ribbonMinimized.toggle() } }
        applySidebarSettings()
        applyRibbonSettings()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func applyRibbonSettings() {
        ribbon.setMinimized(SettingsStore.shared.current.ribbonMinimized)
    }

    func applySidebarSettings() {
        let settings = SettingsStore.shared.current
        sidebar.setCollapsed(settings.sidebarCollapsed)
        grip.isHidden = settings.sidebarCollapsed
        sidebarWidth.constant = settings.sidebarCollapsed
            ? Metrics.sidebarCollapsedWidth
            : clampedWidth(CGFloat(settings.sidebarWidth))
    }

    private func dragSidebar(by delta: CGFloat) {
        sidebarWidth.constant = clampedWidth(sidebarWidth.constant + delta)
    }

    private func saveSidebarWidth() {
        let width = Double(sidebarWidth.constant)
        SettingsStore.shared.update { $0.sidebarWidth = width }
    }

    private func clampedWidth(_ width: CGFloat) -> CGFloat {
        min(max(width, Metrics.sidebarMinWidth), Metrics.sidebarMaxWidth)
    }
}
