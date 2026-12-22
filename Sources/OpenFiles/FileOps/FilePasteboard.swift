// FilePasteboard.swift
// Cut and Copy of files on the general pasteboard, with a private marker that makes Paste move the items.
// Exists to give files Explorer's Cut, where a Cut then Paste moves the items.
// Defines: FilePasteboard, Notification.Name.filePasteboardChanged
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/FilePasteboard.swift.md
import AppKit

extension Notification.Name {
    nonisolated static let filePasteboardChanged = Notification.Name("com.plexpixel.openfiles.filePasteboardChanged")
}

final class FilePasteboard {
    static let shared = FilePasteboard()
    private static let cutMarker = NSPasteboard.PasteboardType("com.plexpixel.openfiles.cut")
    private static let readOptions: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
    /// The pasteboard's change count right after a Cut; any later change on the pasteboard ends the Cut.
    private var cutChangeCount: Int?
    private var cutPaths: Set<String> = []

    private init() {}

    func write(_ urls: [URL], cut: Bool) {
        guard !urls.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let items = urls.map { url -> NSPasteboardItem in
            let item = NSPasteboardItem()
            item.setString(url.absoluteString, forType: .fileURL)
            return item
        }
        if cut { items[0].setData(Data(), forType: Self.cutMarker) }
        pasteboard.writeObjects(items)
        cutChangeCount = cut ? pasteboard.changeCount : nil
        cutPaths = cut ? Set(urls.map(\.path)) : []
        NotificationCenter.default.post(name: .filePasteboardChanged, object: nil)
    }

    /// The file URLs on the pasteboard, and whether this app put them there with Cut.
    func read() -> (urls: [URL], isCut: Bool)? {
        let pasteboard = NSPasteboard.general
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: Self.readOptions) as? [URL],
              !urls.isEmpty else { return nil }
        let isCut = cutChangeCount == pasteboard.changeCount && pasteboard.types?.contains(Self.cutMarker) == true
        return (urls, isCut)
    }

    var canPaste: Bool {
        NSPasteboard.general.canReadObject(forClasses: [NSURL.self], options: Self.readOptions)
    }

    /// Paths the list shows faded while they wait on the pasteboard as a Cut.
    var pendingCutPaths: Set<String> {
        cutChangeCount == NSPasteboard.general.changeCount ? cutPaths : []
    }

    /// Explorer empties the clipboard after a Cut is pasted.
    func finishCut() {
        NSPasteboard.general.clearContents()
        cutChangeCount = nil
        cutPaths = []
        NotificationCenter.default.post(name: .filePasteboardChanged, object: nil)
    }
}
