// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Transcript Dictionary
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation

// MARK: - 2. CUSTOM WORD REPLACEMENT
/// One match of `CustomWordMatcher`: the words heard, the dictionary entry they
/// matched, the text written in their place, the similarity and whether the
/// match was exact. A match can write the words it heard, so `changesText` tells
/// a match that changed the text from one that did not.
public struct CustomWordReplacement: Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case exact
        case fuzzy
    }

    public let heard: String
    public let entryID: UUID
    public let entry: String
    public let written: String
    public let similarity: Double
    public let kind: Kind

    public var changesText: Bool { heard != written }

    public init(heard: String, entryID: UUID, entry: String, written: String, similarity: Double, kind: Kind) {
        self.heard = heard
        self.entryID = entryID
        self.entry = entry
        self.written = written
        self.similarity = similarity
        self.kind = kind
    }
}

// MARK: - 3. CUSTOM WORD REPORT
/// The text after the matcher, with one record per match in reading order.
public struct CustomWordReport: Equatable, Sendable {
    public let text: String
    public let replacements: [CustomWordReplacement]

    public init(text: String, replacements: [CustomWordReplacement]) {
        self.text = text
        self.replacements = replacements
    }
}

// MARK: - 4. MEETING TRANSCRIPT DICTIONARY
/// The dictionary rule for a meeting transcript, shared by the app and the
/// command line so both change a transcript the same way. Each line keeps its
/// timestamp, its speaker label and its line break, and only the text after the
/// label passes through the matcher.
public enum MeetingTranscriptDictionary {
    /// A transcript after the dictionary, with the number of lines it changed.
    public struct Replacement: Equatable, Sendable {
        public let text: String
        public let changedLineCount: Int

        public init(text: String, changedLineCount: Int) {
            self.text = text
            self.changedLineCount = changedLineCount
        }
    }

    /// One match of the matcher and the transcript line it sits on, counted from 1.
    public struct LineReplacement: Equatable, Sendable {
        public let line: Int
        public let replacement: CustomWordReplacement

        public init(line: Int, replacement: CustomWordReplacement) {
            self.line = line
            self.replacement = replacement
        }
    }

    /// A transcript after the dictionary and every match that made it.
    public struct Report: Equatable, Sendable {
        public let text: String
        public let changedLineCount: Int
        public let replacements: [LineReplacement]

        public init(text: String, changedLineCount: Int, replacements: [LineReplacement]) {
            self.text = text
            self.changedLineCount = changedLineCount
            self.replacements = replacements
        }
    }

    public static func splitSpeakerPrefix(_ line: Substring) -> (prefix: Substring, body: Substring) {
        guard let range = line.range(
            of: #"^\[[0-9]{2}:[0-9]{2}(:[0-9]{2})?\] [^:]{1,40}: "#,
            options: .regularExpression
        ) else {
            return (line.prefix(0), line)
        }

        return (line[range], line[range.upperBound...])
    }

    public static func apply(to text: String, customWords: [CustomWord]) -> Replacement {
        let report = applyReporting(to: text, customWords: customWords)
        return Replacement(text: report.text, changedLineCount: report.changedLineCount)
    }

    public static func applyReporting(to text: String, customWords: [CustomWord]) -> Report {
        guard !text.isEmpty, !customWords.isEmpty else {
            return Report(text: text, changedLineCount: 0, replacements: [])
        }

        var changedLineCount = 0
        var replacements: [LineReplacement] = []
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let replacedLines: [String] = lines.enumerated().map { offset, line in
            let (prefix, body) = splitSpeakerPrefix(line)
            let report = CustomWordMatcher.applyReporting(text: String(body), customWords: customWords)
            if report.text != body {
                changedLineCount += 1
            }
            replacements += report.replacements.map { LineReplacement(line: offset + 1, replacement: $0) }
            return String(prefix) + report.text
        }

        return Report(text: replacedLines.joined(separator: "\n"), changedLineCount: changedLineCount, replacements: replacements)
    }
}
