// OpenInOpenFilesService.swift
// The Open in OpenFiles service: folders chosen in Finder's right-click menu or any app's Services menu open here.
// Exists to offer an Open in OpenFiles service, for handing a folder from Finder to this app while Finder is the app for folders.
// Defines: OpenInOpenFilesService
// Notes: docs/notes/app/Sources/OpenFiles/App/OpenInOpenFilesService.swift.md
import AppKit

final class OpenInOpenFilesService: NSObject {
    private let open: ([URL]) -> Void

    init(open: @escaping ([URL]) -> Void) {
        self.open = open
    }

    /// Info.plist names this method in NSServices: NSMessage "openInOpenFiles" becomes openInOpenFiles:userData:error:.
    @objc func openInOpenFiles(_ pasteboard: NSPasteboard, userData: String?,
                               error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        Log.info("Open in OpenFiles service with \(urls.map(\.path))")
        guard !urls.isEmpty else {
            error.pointee = "The pasteboard held no file URLs." as NSString
            return
        }
        open(urls)
        NSApp.activate()
    }
}
