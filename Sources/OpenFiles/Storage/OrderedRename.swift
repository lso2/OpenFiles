// OrderedRename.swift
// Renames a set of items in one folder through temporary names, then to their final names.
// Exists to renumber order prefixes with no two items holding one name at any step, as QuickPane's TwoPhaseRename does.
// Defines: OrderedRename
// Notes: docs/notes/app/Sources/OpenFiles/Storage/OrderedRename.swift.md
import Foundation

nonisolated enum OrderedRename {
    /// Prefix of the temporary names. GroupScanner sorts a name without an order prefix last.
    static let tempPrefix = "~ord~"

    /// Moves each `from` to a temporary name, then each temporary name to its `to`.
    /// Steps whose `from` equals `to` are left alone. On a failure, items still at a temporary name
    /// are moved back to their `from`, and the error of the failing move is rethrown.
    static func apply(_ plan: [(from: URL, to: URL)]) throws {
        let fm = FileManager.default
        var parked: [(from: URL, temp: URL, to: URL)] = []
        do {
            for step in plan where step.from.path != step.to.path {
                let temp = step.from.deletingLastPathComponent().appending(component: tempPrefix + UUID().uuidString)
                try fm.moveItem(at: step.from, to: temp)
                parked.append((step.from, temp, step.to))
            }
            for step in parked {
                try fm.moveItem(at: step.temp, to: step.to)
            }
        } catch {
            for step in parked where UniqueName.isTaken(step.temp) {
                try? fm.moveItem(at: step.temp, to: step.from)
            }
            throw error
        }
    }
}
