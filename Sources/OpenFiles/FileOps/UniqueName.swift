// UniqueName.swift
// Picks free names for Keep Both, same-folder copies, new folders, and aliases.
// Exists to define each naming rule once, for the commands and for tests against a real folder.
// Defines: UniqueName
// Notes: docs/notes/app/Sources/OpenFiles/FileOps/UniqueName.swift.md
import Darwin
import Foundation

nonisolated enum UniqueName {
    /// Splits "report.txt" into ("report", ".txt"). A folder, a leading-dot name, or a trailing dot has no extension.
    static func split(_ name: String, hasExtension: Bool) -> (base: String, ext: String) {
        guard hasExtension, let dot = name.lastIndex(of: "."), dot != name.startIndex,
              name.index(after: dot) != name.endIndex else { return (name, "") }
        return (String(name[..<dot]), String(name[dot...]))
    }

    /// Explorer's Keep Both name: "report (2).txt", then "report (3).txt".
    static func keepBoth(_ name: String, in folder: URL, hasExtension: Bool) -> URL {
        let (base, ext) = split(name, hasExtension: hasExtension)
        return firstFree(in: folder) { "\(base) (\($0 + 1))\(ext)" }
    }

    /// Explorer's same-folder copy name: "report - Copy.txt", then "report - Copy (2).txt".
    static func copy(_ name: String, in folder: URL, hasExtension: Bool) -> URL {
        let (base, ext) = split(name, hasExtension: hasExtension)
        return firstFree(in: folder) { $0 == 1 ? "\(base) - Copy\(ext)" : "\(base) - Copy (\($0))\(ext)" }
    }

    /// Explorer's new folder name: "New folder", then "New folder (2)".
    static func newFolder(in folder: URL) -> URL {
        firstFree(in: folder) { $0 == 1 ? "New folder" : "New folder (\($0))" }
    }

    /// Explorer's new text file name: "New Text Document.txt", then "New Text Document (2).txt".
    static func newTextDocument(in folder: URL) -> URL {
        firstFree(in: folder) { $0 == 1 ? "New Text Document.txt" : "New Text Document (\($0)).txt" }
    }

    /// Finder's alias name: "report.txt alias", then "report.txt alias 2".
    static func alias(of name: String, in folder: URL) -> URL {
        firstFree(in: folder) { $0 == 1 ? "\(name) alias" : "\(name) alias \($0)" }
    }

    /// True when anything is at `url`, including a symlink whose target is missing.
    static func isTaken(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0
    }

    private static func firstFree(in folder: URL, _ candidate: (Int) -> String) -> URL {
        var n = 1
        while true {
            let url = folder.appending(component: candidate(n))
            if !isTaken(url) { return url }
            n += 1
        }
    }
}
