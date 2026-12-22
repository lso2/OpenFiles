// DropRules.swift
// Picks the operation for a file drop: move within one volume, copy across volumes, Option copies, Command moves,
// and Option-Command makes aliases.
// Exists to compute one operation per drag for both the details list and the pane's rows.
// Defines: DropRules
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/DropRules.swift.md
import AppKit

enum DropRules {
    private static let readOptions: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]

    /// The file URLs being dragged, or nil when the drag holds none.
    static func fileURLs(from info: any NSDraggingInfo) -> [URL]? {
        let urls = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: readOptions) as? [URL]
        guard let urls, !urls.isEmpty else { return nil }
        return urls
    }

    /// True while Option or Command is held, the keys that skip the pane's drop menu.
    static var modifierHeld: Bool {
        !NSEvent.modifierFlags.intersection([.option, .command]).isEmpty
    }

    /// The operation for dropping `sources` into `destination` with the keys held now.
    static func operation(info: any NSDraggingInfo, sources: [URL], destination: URL) -> NSDragOperation {
        let wanted: NSDragOperation
        switch NSEvent.modifierFlags.intersection([.option, .command]) {
        case [.option, .command]:
            wanted = .link
        case [.option]:
            wanted = .copy
        case [.command]:
            wanted = .move
        default:
            wanted = sources.allSatisfy { FileTransfer.sameVolume($0, destination) } ? .move : .copy
        }
        return allowed(wanted, by: info.draggingSourceOperationMask)
    }

    /// The wanted operation when the drag source allows it; otherwise copy, move, then link, as in QuickPane's
    /// FileDropOps.ComputeEffect.
    static func allowed(_ wanted: NSDragOperation, by mask: NSDragOperation) -> NSDragOperation {
        func permits(_ operation: NSDragOperation) -> Bool {
            switch operation {
            case .move:
                // AppKit reports Command-drags as generic, which counts as a move.
                return !mask.intersection([.move, .generic]).isEmpty
            case .link:
                // An alias only reads the source. AppKit reports Option-Command drags as copy and generic.
                return !mask.intersection([.link, .copy, .generic]).isEmpty
            default:
                return mask.contains(operation)
            }
        }
        if permits(wanted) { return wanted }
        for fallback in [NSDragOperation.copy, .move, .link] where permits(fallback) { return fallback }
        return []
    }
}
