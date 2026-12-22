// AliasFile.swift
// Creates and resolves the Finder alias files that back each pin.
// Exists to read and write pins as macOS alias files, the counterpart of QuickPane's .lnk shortcuts.
// Defines: AliasFile
// Notes: docs/notes/app/Sources/OpenFiles/Storage/AliasFile.swift.md
import Foundation

nonisolated enum AliasFile {
    static func create(at link: URL, pointingTo target: URL) throws {
        let data = try target.bookmarkData(
            options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
        try URL.writeBookmarkData(data, to: link)
    }

    /// Resolves without UI and without mounting, the options under which a pin to an offline server cannot stall the scan.
    static func resolve(_ link: URL) throws -> URL {
        try URL(resolvingAliasFileAt: link, options: [.withoutUI, .withoutMounting])
    }
}
