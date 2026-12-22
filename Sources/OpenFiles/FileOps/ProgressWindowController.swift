// ProgressWindowController.swift
// Explorer's progress dialog: percent in the title, a bar, the current name, items remaining, and Cancel.
// Exists to show the progress of long copies, moves, deletes, and undos, and to let the user stop them.
// Defines: ProgressWindowController
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/ProgressWindowController.swift.md
import AppKit

final class ProgressWindowController: NSWindowController, NSWindowDelegate {
    private let progress: OperationProgress
    private let headline = NSTextField(labelWithString: "")
    private let bar = NSProgressIndicator()
    private let nameLabel = NSTextField(labelWithString: "")
    private let remainingLabel = NSTextField(labelWithString: "")
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private var refreshTimer: Timer?
    private var showTimer: Timer?
    private var finished = false
    private var appeared = false
    private var promptOpen = false

    init(progress: OperationProgress, headline text: String) {
        self.progress = progress
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 150),
                            styleMask: [.titled, .closable], backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.title = "0% complete"
        super.init(window: panel)
        panel.delegate = self
        buildContent(in: panel, headline: text)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// More counted items than this shows the window with no wait, the spec's rule beside the 1-second one.
    nonisolated static let itemThreshold = 20

    /// Shows the window when the operation is still running after `delay` seconds, as Explorer does,
    /// or as soon as the operation has counted more than `itemThreshold` items. Checked every 0.1 seconds.
    func showIfStillRunning(after delay: TimeInterval) {
        showTimer?.invalidate()
        let start = Date()
        let progress = self.progress
        showTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
            let due = Date().timeIntervalSince(start) >= delay || progress.snapshot.filesTotal > Self.itemThreshold
            guard due else { return }
            timer.invalidate()
            MainActor.assumeIsolated { self?.appear() }
        }
    }

    func finish() {
        finished = true
        showTimer?.invalidate()
        refreshTimer?.invalidate()
        window?.close()
    }

    /// Takes the window off screen while a conflict prompt is waiting for an answer and needs to be in view.
    func hideForPrompt() {
        promptOpen = true
        showTimer?.invalidate()
        window?.orderOut(nil)
    }

    /// Shows the window again after the prompt, or starts the show delay again when it had not appeared yet.
    func showAfterPrompt() {
        promptOpen = false
        guard !finished else { return }
        if appeared {
            window?.orderFront(nil)
        } else {
            showIfStillRunning(after: 1)
        }
    }

    private func appear() {
        guard !finished, !promptOpen else { return }
        appeared = true
        refresh()
        window?.center()
        showWindow(nil)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    private func refresh() {
        let snapshot = progress.snapshot
        var fraction = 0.0
        if snapshot.bytesTotal > 0 {
            fraction = Double(snapshot.bytesDone) / Double(snapshot.bytesTotal)
        } else if snapshot.filesTotal > 0 {
            fraction = Double(snapshot.filesDone) / Double(snapshot.filesTotal)
        }
        let clamped = min(max(fraction, 0), 1)
        bar.doubleValue = clamped * 100
        window?.title = "\(Int(clamped * 100))% complete"
        nameLabel.stringValue = "Name: \(snapshot.currentName)"
        let items = max(snapshot.filesTotal - snapshot.filesDone, 0)
        let bytes = max(snapshot.bytesTotal - snapshot.bytesDone, 0)
        remainingLabel.stringValue = bytes > 0
            ? "Items remaining: \(items) (\(FileFormat.summarySize(bytes)))"
            : "Items remaining: \(items)"
    }

    @objc private func cancelClicked(_ sender: Any?) {
        progress.cancel()
        cancelButton.isEnabled = false
        headline.stringValue = "Canceling"
    }

    // The close button cancels; the window closes when the operation stops.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        cancelClicked(nil)
        return false
    }

    private func buildContent(in panel: NSPanel, headline text: String) {
        headline.stringValue = text
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0
        bar.maxValue = 100
        for label in [headline, nameLabel, remainingLabel] {
            label.lineBreakMode = .byTruncatingMiddle
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        nameLabel.textColor = .secondaryLabelColor
        remainingLabel.textColor = .secondaryLabelColor
        cancelButton.target = self
        cancelButton.action = #selector(cancelClicked(_:))
        cancelButton.keyEquivalent = "\u{1b}"

        // A horizontal row with trailing gravity places Cancel at the right edge.
        let buttonRow = NSStackView()
        buttonRow.orientation = .horizontal
        buttonRow.addView(cancelButton, in: .trailing)
        let stack = NSStackView(views: [headline, bar, nameLabel, remainingLabel, buttonRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.setCustomSpacing(14, after: remainingLabel)
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        panel.contentView = content
        var constraints = [
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 440),
        ]
        for view in [headline, bar, nameLabel, remainingLabel, buttonRow] as [NSView] {
            constraints.append(view.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40))
        }
        NSLayoutConstraint.activate(constraints)
    }
}
