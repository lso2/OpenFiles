// TypeTextCache.swift
// The Type column text for files, read from the first entry of each kind and reused for the rest of one listing.
// Exists to read the Type text once per kind of file in a listing.
// Defines: TypeTextCache
// Notes: docs/notes/app/Sources/OpenFiles/FileList/TypeTextCache.swift.md
import Foundation

nonisolated struct TypeTextCache {
    /// Entries that match on all three show the same text. The executable flag splits extensionless files and tools.
    private struct Kind: Hashable {
        let pathExtension: String
        let contentType: String
        let executable: Bool
    }

    private var texts: [Kind: String] = [:]

    /// `values` must include contentTypeKey and isExecutableKey.
    mutating func text(for url: URL, values: URLResourceValues?) -> String {
        let kind = Kind(pathExtension: url.pathExtension.lowercased(),
                        contentType: values?.contentType?.identifier ?? "",
                        executable: values?.isExecutable ?? false)
        if let text = texts[kind] { return text }
        let text = (try? url.resourceValues(forKeys: [.localizedTypeDescriptionKey]))?.localizedTypeDescription ?? "File"
        texts[kind] = text
        return text
    }
}
