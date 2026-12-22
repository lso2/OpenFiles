// SearchQuery.swift
// Reads the search box text as Explorer does: words and quoted phrases, plus kind:=, size:, and datemodified: filters.
// Exists to give the Refine menus, Spotlight, and the folder crawl one parsed query.
// Defines: SearchQuery
// Notes: docs/notes/app/Sources/OpenFiles/Search/SearchQuery.swift.md
import Foundation

nonisolated struct SearchQuery: Equatable, Sendable {
    /// Words and quoted phrases that must each appear in the name, or in the contents when Spotlight finds them there.
    var terms: [String] = []
    var kind: SearchKind?
    var size: SearchSize?
    var date: SearchDate?

    var isEmpty: Bool {
        terms.isEmpty && kind == nil && size == nil && date == nil
    }

    /// Unknown key:value tokens, such as author:me, stay as plain terms.
    static func parse(_ text: String) -> SearchQuery {
        var query = SearchQuery()
        let tokens = tokenize(text)
        var index = 0
        while index < tokens.count {
            let token = tokens[index]
            let lower = token.lowercased()
            if let value = value(of: "kind:", in: lower), let kind = SearchKind(rawValue: String(value.drop { $0 == "=" })) {
                query.kind = kind
            } else if let value = value(of: "size:", in: lower), let size = SearchSize(rawValue: value) {
                query.size = size
            } else if let value = value(of: "datemodified:", in: lower), let date = SearchDate(rawValue: value) {
                query.date = date
            } else if let value = value(of: "datemodified:", in: lower), index + 1 < tokens.count,
                      let date = SearchDate(rawValue: value + " " + tokens[index + 1].lowercased()) {
                // Two-word values: datemodified:this week.
                query.date = date
                index += 1
            } else {
                query.terms.append(token)
            }
            index += 1
        }
        return query
    }

    /// The search box text for this query: terms, then the filters in Explorer's spelling.
    var text: String {
        var parts = terms.map { $0.contains(" ") ? "\"\($0)\"" : $0 }
        if let kind { parts.append("kind:=\(kind.rawValue)") }
        if let size { parts.append("size:\(size.rawValue)") }
        if let date { parts.append("datemodified:\(date.rawValue)") }
        return parts.joined(separator: " ")
    }

    /// True when every term appears in `name`, ignoring case and diacritics.
    func nameMatches(_ name: String) -> Bool {
        terms.allSatisfy { name.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    func filtersMatch(_ item: FileItem, now: Date) -> Bool {
        (kind?.matches(item) ?? true) && (size?.matches(item) ?? true) && (date?.matches(item, now: now) ?? true)
    }

    // Whitespace separates tokens except inside double quotes, which are dropped.
    private static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quoted = false
        for character in text {
            if character == "\"" {
                quoted.toggle()
            } else if character.isWhitespace && !quoted {
                if !current.isEmpty { tokens.append(current) }
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private static func value(of key: String, in token: String) -> String? {
        token.hasPrefix(key) ? String(token.dropFirst(key.count)) : nil
    }
}
