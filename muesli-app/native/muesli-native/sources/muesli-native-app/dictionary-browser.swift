// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Browser
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore

// MARK: - 2. DICTIONARY SORT
enum DictionarySort: String, CaseIterable, Identifiable, Sendable {
    case newest, oldest, alphabetical, reverseAlphabetical

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newest: return "Recently added"
        case .oldest: return "Oldest first"
        case .alphabetical: return "A to Z"
        case .reverseAlphabetical: return "Z to A"
        }
    }
}

// MARK: - 3. DICTIONARY REPLACEMENT FILTER
enum DictionaryReplacementFilter: String, CaseIterable, Identifiable, Sendable {
    case all, withReplacement, plain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All words"
        case .withReplacement: return "With replacement"
        case .plain: return "Plain words"
        }
    }
}

// MARK: - 4. DICTIONARY THRESHOLD FILTER
enum DictionaryThresholdFilter: String, CaseIterable, Identifiable, Sendable {
    case all, strict, standard, loose

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Any threshold"
        case .strict: return "Strict, above 85%"
        case .standard: return "Default, 85%"
        case .loose: return "Loose, below 85%"
        }
    }
}

// MARK: - 5. DICTIONARY TAG FILTER
enum DictionaryTagFilter: Hashable, Sendable {
    case all
    case untagged
    case tag(String)
}

// MARK: - 6. DICTIONARY TAG COUNT
struct DictionaryTagCount: Equatable, Sendable {
    let tag: String
    let count: Int
}

// MARK: - 7. DICTIONARY QUERY
struct DictionaryQuery: Equatable, Sendable {
    var search = ""
    var sort: DictionarySort = .newest
    var replacement: DictionaryReplacementFilter = .all
    var threshold: DictionaryThresholdFilter = .all
    var tag: DictionaryTagFilter = .all

    var isFiltering: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || replacement != .all || threshold != .all || tag != .all
    }

    mutating func clearFilters() {
        search = ""
        replacement = .all
        threshold = .all
        tag = .all
    }

    func resolved(against words: [CustomWord]) -> DictionaryQuery {
        guard case let .tag(name) = tag else { return self }
        let key = name.lowercased()
        guard !words.contains(where: { $0.tags.contains { $0.lowercased() == key } }) else { return self }
        var copy = self
        copy.tag = .all
        return copy
    }
}

// MARK: - 8. DICTIONARY BROWSER
enum DictionaryBrowser {
    static let defaultThresholdPercent = 85

    static func foldedKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    static func matches(_ word: CustomWord, query: DictionaryQuery) -> Bool {
        let needle = foldedKey(query.search.trimmingCharacters(in: .whitespacesAndNewlines))
        if !needle.isEmpty,
           !foldedKey(word.word).contains(needle),
           !foldedKey(word.replacement ?? "").contains(needle) {
            return false
        }
        let hasReplacement = !(word.replacement ?? "").isEmpty
        switch query.replacement {
        case .all: break
        case .withReplacement: if !hasReplacement { return false }
        case .plain: if hasReplacement { return false }
        }
        let percent = Int((word.matchingThreshold * 100).rounded())
        switch query.threshold {
        case .all: break
        case .strict: if percent <= defaultThresholdPercent { return false }
        case .standard: if percent != defaultThresholdPercent { return false }
        case .loose: if percent >= defaultThresholdPercent { return false }
        }
        switch query.tag {
        case .all: break
        case .untagged: if !word.tags.isEmpty { return false }
        case let .tag(name):
            let key = name.lowercased()
            if !word.tags.contains(where: { $0.lowercased() == key }) { return false }
        }
        return true
    }

    static func sorted(_ words: [CustomWord], by sort: DictionarySort) -> [CustomWord] {
        let indexed = Array(words.enumerated())
        switch sort {
        case .oldest, .newest:
            let oldest = indexed.sorted { a, b in
                switch (a.element.addedAt, b.element.addedAt) {
                case (nil, nil): return a.offset < b.offset
                case (nil, _): return true
                case (_, nil): return false
                case let (x?, y?): return x == y ? a.offset < b.offset : x < y
                }
            }.map(\.element)
            return sort == .oldest ? oldest : Array(oldest.reversed())
        case .alphabetical, .reverseAlphabetical:
            let ascending = sort == .alphabetical
            let keyed = indexed.map { (offset: $0.offset, element: $0.element, key: foldedKey($0.element.word)) }
            return keyed.sorted { a, b in
                if a.key == b.key { return a.offset < b.offset }
                return ascending ? a.key < b.key : a.key > b.key
            }.map(\.element)
        }
    }

    static func visible(_ words: [CustomWord], query: DictionaryQuery) -> [CustomWord] {
        let resolved = query.resolved(against: words)
        return sorted(words.filter { matches($0, query: resolved) }, by: resolved.sort)
    }

    static func tagCounts(in words: [CustomWord]) -> [DictionaryTagCount] {
        var spelling: [String: String] = [:]
        var counts: [String: Int] = [:]
        for word in words {
            for tag in word.tags {
                let key = tag.lowercased()
                if spelling[key] == nil { spelling[key] = tag }
                counts[key, default: 0] += 1
            }
        }
        return counts.keys
            .sorted { foldedKey($0) < foldedKey($1) }
            .map { DictionaryTagCount(tag: spelling[$0] ?? $0, count: counts[$0] ?? 0) }
    }

    static func displayedTagFilter(_ filter: DictionaryTagFilter, tagCounts: [DictionaryTagCount]) -> DictionaryTagFilter {
        guard case let .tag(name) = filter else { return filter }
        let key = name.lowercased()
        guard let match = tagCounts.first(where: { $0.tag.lowercased() == key }) else { return .all }
        return .tag(match.tag)
    }

    static func canonicalTag(_ raw: String, existing: [String]) -> String? {
        guard let cleaned = CustomWord.normalizedTags([raw]).first else { return nil }
        let key = cleaned.lowercased()
        return existing.first { $0.lowercased() == key } ?? cleaned
    }

    static func countLabel(visible: Int, total: Int) -> String {
        let noun = total == 1 ? "word" : "words"
        return visible == total ? "\(total) \(noun)" : "\(visible) of \(total) \(noun)"
    }

    static func effectiveSelection(_ selection: Set<UUID>, visible: [CustomWord]) -> Set<UUID> {
        selection.intersection(visible.map(\.id))
    }

    static func deleteTitle(count: Int) -> String {
        count == 1 ? "Delete 1 word?" : "Delete \(count) words?"
    }
}

// MARK: - 9. DICTIONARY EDITS
enum DictionaryEdits {
    static func adding(tag: String, to ids: Set<UUID>, in words: [CustomWord]) -> [CustomWord] {
        let existing = DictionaryBrowser.tagCounts(in: words).map(\.tag)
        guard let canonical = DictionaryBrowser.canonicalTag(tag, existing: existing) else { return words }
        return words.map { word in
            guard ids.contains(word.id) else { return word }
            var copy = word
            copy.tags = CustomWord.normalizedTags(word.tags + [canonical])
            return copy
        }
    }

    static func removing(tag: String, from ids: Set<UUID>, in words: [CustomWord]) -> [CustomWord] {
        let key = tag.lowercased()
        return words.map { word in
            guard ids.contains(word.id) else { return word }
            var copy = word
            copy.tags = word.tags.filter { $0.lowercased() != key }
            return copy
        }
    }

    static func removing(ids: Set<UUID>, from words: [CustomWord]) -> [CustomWord] {
        words.filter { !ids.contains($0.id) }
    }
}
