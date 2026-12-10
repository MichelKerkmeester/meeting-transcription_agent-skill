// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Vocabulary
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

enum MeetingVocabulary {
    // The line rule lives in MuesliCore so the command line changes a transcript the same way.
    typealias Replacement = MeetingTranscriptDictionary.Replacement

    static let hintTokenBudget = 32
    static let hintTermLimit = 256

    @TaskLocal static var activeHintTerms: [String] = []

    static func splitSpeakerPrefix(_ line: Substring) -> (prefix: Substring, body: Substring) {
        MeetingTranscriptDictionary.splitSpeakerPrefix(line)
    }

    static func apply(to text: String, customWords: [CustomWord]) -> Replacement {
        MeetingTranscriptDictionary.apply(to: text, customWords: customWords)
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
