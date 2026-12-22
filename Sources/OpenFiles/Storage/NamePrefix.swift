// NamePrefix.swift
// Reads and writes the order prefix in group, tab, and pin names, as in 01_Library and 001_Desktop.
// Exists to read and write the order prefixes in names, as in QuickPane's GroupStore.cs Split, UniqueDir, and UniqueLink.
// Defines: NamePrefix
// Notes: docs/notes/app/Sources/OpenFiles/Storage/NamePrefix.swift.md
import Foundation

nonisolated enum NamePrefix {
    /// Splits "01_Library" into (1, "Library"). A name with no numeric prefix sorts last.
    static func split(_ raw: String) -> (order: Int, name: String) {
        guard let underscore = raw.firstIndex(of: "_") else { return (Int.max, raw) }
        let digits = raw[..<underscore]
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }), let order = Int(digits) else {
            return (Int.max, raw)
        }
        return (order, String(raw[raw.index(after: underscore)...]))
    }

    /// Group and tab folder name, two-digit prefix.
    static func folderName(order: Int, name: String) -> String {
        String(format: "%02d_", order) + name
    }

    /// Pin alias file name, three-digit prefix.
    static func pinName(order: Int, name: String) -> String {
        String(format: "%03d_", order) + name
    }
}
