// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Metadata
// ───────────────────────────────────────────────────────────────
import Foundation

public extension CustomWord {
    static func normalizedTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in tags {
            let cleaned = tag.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            guard !cleaned.isEmpty, seen.insert(cleaned.lowercased()).inserted else { continue }
            result.append(cleaned)
        }
        return result
    }

    static func wholeSecond(_ date: Date) -> Date {
        Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
    }

    static func addedAtString(from date: Date) -> String {
        wholeSecond(date).formatted(.iso8601)
    }

    static func date(fromAddedAt string: String) -> Date? {
        try? Date(string, strategy: .iso8601)
    }

    func stamped(at now: Date) -> CustomWord {
        guard addedAt == nil else { return self }
        var copy = self
        copy.addedAt = Self.wholeSecond(now)
        return copy
    }
}
