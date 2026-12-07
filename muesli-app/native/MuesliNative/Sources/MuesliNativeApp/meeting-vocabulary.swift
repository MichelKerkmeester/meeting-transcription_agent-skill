// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Vocabulary
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

enum MeetingVocabulary {
    struct Replacement: Equatable, Sendable {
        let text: String
        let changedLineCount: Int
    }

    static let hintTokenBudget = 32
    static let hintTermLimit = 256

    @TaskLocal static var activeHintTerms: [String] = []

    static func splitSpeakerPrefix(_ line: Substring) -> (prefix: Substring, body: Substring) {
        guard let range = line.range(
            of: #"^\[[0-9]{2}:[0-9]{2}(:[0-9]{2})?\] [^:]{1,40}: "#,
            options: .regularExpression
        ) else {
            return (line.prefix(0), line)
        }

        return (line[range], line[range.upperBound...])
    }

    static func apply(to text: String, customWords: [CustomWord]) -> Replacement {
        guard !text.isEmpty, !customWords.isEmpty else {
            return Replacement(text: text, changedLineCount: 0)
        }

        var changedLineCount = 0
        let lines: [String] = text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            let (prefix, body) = splitSpeakerPrefix(line)
            let replaced = CustomWordMatcher.apply(text: String(body), customWords: customWords)
            if replaced != body {
                changedLineCount += 1
            }
            return String(prefix) + replaced
        }

        return Replacement(text: lines.joined(separator: "\n"), changedLineCount: changedLineCount)
    }

    static func applyOffMain(to text: String, customWords: [CustomWord]) async -> Replacement {
        await Task.detached(priority: .userInitiated) {
            apply(to: text, customWords: customWords)
        }.value
    }

    static func liveLine(timestampLabel: String, speaker: String, text: String, customWords: [CustomWord]) -> String {
        "[\(timestampLabel)] \(speaker): " + apply(to: text, customWords: customWords).text
    }

    static func hintTerms(from customWords: [CustomWord]) -> [String] {
        var terms: [String] = []
        var seen: Set<String> = []

        for entry in customWords {
            guard terms.count < hintTermLimit else { break }

            let target = entry.targetWord.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !target.isEmpty, seen.insert(target.lowercased()).inserted else { continue }

            terms.append(target)
        }

        return terms
    }

    // Follows tokens(for:tokenize:specialTokenBegin:tokenBudget:) in WhisperVocabularyPrompt.swift of
    // Meeting Transcriber, github.com/pasrom/meeting-transcriber. MIT License, Copyright (c) 2025 pasrom.
    static func promptTokens(
        for terms: [String],
        specialTokenBegin: Int,
        budget: Int = hintTokenBudget,
        encode: (String) -> [Int]
    ) -> [Int] {
        guard budget > 0 else { return [] }

        var tokens: [Int] = []
        for term in terms.prefix(hintTermLimit) {
            guard tokens.count < budget else { break }

            let encoded = encode(" " + term).filter { $0 < specialTokenBegin }
            guard !encoded.isEmpty, tokens.count + encoded.count <= budget else { continue }

            tokens.append(contentsOf: encoded)
        }

        return tokens
    }
}
