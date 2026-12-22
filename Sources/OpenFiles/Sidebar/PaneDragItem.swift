// PaneDragItem.swift
// The item of a drag inside the pane: a pin, a tab, or a group, named by its path on disk, and how to find it again.
// Exists to give pin, tab, and group drags one pasteboard type, as QuickPane's PinFormat, TabFormat, and GroupFormat.
// Defines: PaneDragItem, NSPasteboard.PasteboardType.paneItem, GroupStore lookups by path (extension)
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/PaneDragItem.swift.md
import AppKit

extension NSPasteboard.PasteboardType {
    /// Private to the app: other apps receive nothing from a pane drag.
    static let paneItem = NSPasteboard.PasteboardType("com.plexpixel.openfiles.pane-item")
}

enum PaneDragItem: Equatable {
    /// A pin, named by its alias file.
    case pin(URL)
    /// A tab, named by its tab folder.
    case tab(URL)
    /// A group, named by its group folder.
    case group(URL)

    var pasteboardItem: NSPasteboardItem {
        let item = NSPasteboardItem()
        item.setString(encoded, forType: .paneItem)
        return item
    }

    /// Reads the item of a pane drag; nil for any other drag.
    init?(pasteboard: NSPasteboard) {
        guard let text = pasteboard.string(forType: .paneItem) else { return nil }
        let parts = text.split(separator: "\n", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        let url = URL(fileURLWithPath: parts[1])
        switch parts[0] {
        case "pin": self = .pin(url)
        case "tab": self = .tab(url)
        case "group": self = .group(url)
        default: return nil
        }
    }

    private var encoded: String {
        switch self {
        case .pin(let url): "pin\n" + url.path
        case .tab(let url): "tab\n" + url.path
        case .group(let url): "group\n" + url.path
        }
    }
}

extension GroupStore {
    /// The pin whose alias file is `link`, with its tab and group, in the current groups.
    func pinPlace(link: URL) -> PinPlace? {
        for group in groups {
            for tab in group.tabs {
                if let pin = tab.pins.first(where: { $0.linkURL.path == link.path }) {
                    return PinPlace(group: group, tab: tab, pin: pin)
                }
            }
        }
        return nil
    }

    /// The tab whose folder is `folder`, with its group, in the current groups.
    func tabPlace(folder: URL) -> (group: PinnedGroup, tab: PinnedTab)? {
        for group in groups {
            if let tab = group.tabs.first(where: { $0.folder.path == folder.path }) { return (group, tab) }
        }
        return nil
    }

    /// The group whose folder is `folder`, in the current groups.
    func group(folder: URL) -> PinnedGroup? {
        groups.first { $0.folder.path == folder.path }
    }
}
