// NavigationHistory.swift
// Back, Forward, and recent-location lists for one Explorer window.
// Exists to record a move in a window's history only after the new folder has loaded.
// Defines: NavigationKind, NavigationHistory
// Notes: docs/notes/app/Sources/OpenFiles/Window/NavigationHistory.swift.md
import Foundation

enum NavigationKind {
    case new, back, forward, reload
}

struct NavigationHistory {
    private(set) var backStack: [URL] = []
    private(set) var forwardStack: [URL] = []
    private(set) var recent: [URL] = []

    var backTarget: URL? { backStack.last }
    var forwardTarget: URL? { forwardStack.last }

    /// Applies a completed move from `previous` to `current`.
    mutating func record(_ kind: NavigationKind, from previous: URL, to current: URL) {
        switch kind {
        case .new:
            if previous != current {
                backStack.append(previous)
                forwardStack.removeAll()
            }
        case .back:
            if !backStack.isEmpty { backStack.removeLast() }
            forwardStack.append(previous)
        case .forward:
            if !forwardStack.isEmpty { forwardStack.removeLast() }
            backStack.append(previous)
        case .reload:
            break
        }
        recent.removeAll { $0 == current }
        recent.insert(current, at: 0)
        if recent.count > 10 { recent.removeLast(recent.count - 10) }
    }
}
