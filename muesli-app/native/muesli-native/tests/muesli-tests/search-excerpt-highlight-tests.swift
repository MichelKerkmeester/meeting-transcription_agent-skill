// ───────────────────────────────────────────────────────────────
// MODULE: Search Excerpt Highlight Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

@Suite("Search excerpt highlight")
struct SearchExcerptHighlightTests {
    @Test("Query terms drop short words, lowercase, deduplicate and lead with the longest")
    func queryTerms() {
        #expect(SearchExcerptHighlight.terms(in: "Quillet  beta q") == ["quillet", "beta"])
        #expect(SearchExcerptHighlight.terms(in: "   ") == [])
    }

    @Test("Every occurrence of every term becomes a range in text order")
    func matchRanges() {
        let text = "Ship the Quillet beta; quillet!"
        let ranges = SearchExcerptHighlight.ranges(in: text, terms: ["quillet", "beta"])
        #expect(ranges.count == 3)
        #expect(ranges.map { String(text[$0]) } == ["Quillet", "beta", "quillet"])
        #expect(ranges.map { text.distance(from: text.startIndex, to: $0.lowerBound) } == [9, 17, 23])
    }

    @Test("A term matches text that carries different diacritics")
    func diacriticInsensitiveMatch() {
        let text = "Résumé"
        let ranges = SearchExcerptHighlight.ranges(in: text, terms: ["resume"])
        #expect(ranges.count == 1)
        #expect(ranges.first.map { String(text[$0]) } == "Résumé")
    }

    @Test("Overlapping terms become one merged range")
    func overlappingTermsMerge() {
        let text = "roadmap"
        let ranges = SearchExcerptHighlight.ranges(in: text, terms: ["road", "roadmap"])
        #expect(ranges.count == 1)
        #expect(ranges.first == text.startIndex..<text.endIndex)
    }

    @Test("No terms leave the text untouched")
    func emptyTermsLeaveTextAlone() {
        let text = "Ship the Quillet beta"
        #expect(SearchExcerptHighlight.ranges(in: text, terms: []).isEmpty)
        let attributed = SearchExcerptHighlight.attributed(text, terms: [], background: .red)
        #expect(String(attributed.characters) == text)
        #expect(attributed.runs.allSatisfy { $0.backgroundColor == nil })
    }

    @Test("The attributed text keeps its characters and tints each match")
    func attributedTextTintsMatches() {
        let text = "Ship the Quillet beta; quillet!"
        let attributed = SearchExcerptHighlight.attributed(text, terms: ["quillet", "beta"], background: .red)
        #expect(String(attributed.characters) == text)
        let firstMatch = SearchExcerptHighlight.ranges(in: text, terms: ["quillet", "beta"]).first
        let firstTinted = attributed.runs.first { $0.backgroundColor != nil }
        #expect(firstTinted.map { String(attributed[$0.range].characters) } == "Quillet")
        #expect(firstTinted?.range.lowerBound == firstMatch.flatMap { AttributedString.Index($0.lowerBound, within: attributed) })
    }
}
