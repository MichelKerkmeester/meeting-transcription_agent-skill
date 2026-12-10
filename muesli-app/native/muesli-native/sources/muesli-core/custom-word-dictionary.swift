// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Dictionary
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation

// MARK: - 2. CUSTOM WORD DICTIONARY CODEC
/// Portable import/export support for Muesli's personal dictionary.
///
/// The portable format is a JSON array of `{word, replacement,
/// matching_threshold}` objects. The decoder also accepts an app `config.json`
/// object containing the same array under `custom_words`, which makes the
/// dictionary usable from both the app and `muesli-cli` without duplicating
/// format handling.
public enum CustomWordDictionaryCodec {
    public struct MergeResult: Equatable {
        public let words: [CustomWord]
        public let addedCount: Int
        public let updatedCount: Int
        public let skippedCount: Int

        public init(words: [CustomWord], addedCount: Int, updatedCount: Int, skippedCount: Int) {
            self.words = words
            self.addedCount = addedCount
            self.updatedCount = updatedCount
            self.skippedCount = skippedCount
        }
    }

    public struct DecodeResult: Equatable, Sendable {
        public let words: [CustomWord]
        public let adjustedThresholdCount: Int

        public init(words: [CustomWord], adjustedThresholdCount: Int) {
            self.words = words
            self.adjustedThresholdCount = adjustedThresholdCount
        }
    }

    public enum Error: Swift.Error, Equatable, LocalizedError {
        case invalidFormat
        case notJSON
        case invalidEntry(index: Int, field: String)

        public var errorDescription: String? {
            switch self {
            case .invalidFormat:
                return "The file is not a valid muesli dictionary."
            case .notJSON:
                return "The file is not valid JSON."
            case let .invalidEntry(index, field):
                return "Entry \(index + 1) has a missing or invalid \(field)."
            }
        }
    }

    /// Decodes either a portable dictionary array or an app `config.json`.
    public static func decode(_ data: Data) throws -> [CustomWord] {
        try decodeReportingAdjustments(data).words
    }

    /// Decodes either format and counts entries whose matching threshold sits
    /// outside the range the app supports.
    public static func decodeReportingAdjustments(_ data: Data) throws -> DecodeResult {
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw Error.notJSON
        }

        let entries: [Any]
        if let array = parsed as? [Any] {
            entries = array
        } else if let object = parsed as? [String: Any], let array = object["custom_words"] as? [Any] {
            entries = array
        } else {
            throw Error.invalidFormat
        }

        var adjustedThresholdCount = 0
        for (index, entry) in entries.enumerated() {
            guard let object = entry as? [String: Any] else {
                throw Error.invalidEntry(index: index, field: "entry")
            }
            guard object["word"] is String else {
                throw Error.invalidEntry(index: index, field: "word")
            }
            if let replacement = object["replacement"], !(replacement is NSNull), !(replacement is String) {
                throw Error.invalidEntry(index: index, field: "replacement")
            }
            if let threshold = object["matching_threshold"], !(threshold is NSNull) {
                guard let number = threshold as? NSNumber else {
                    throw Error.invalidEntry(index: index, field: "matching_threshold")
                }
                if !CustomWord.thresholdRange.contains(number.doubleValue) {
                    adjustedThresholdCount += 1
                }
            }
        }

        let decoder = JSONDecoder()
        if let words = try? decoder.decode([CustomWord].self, from: data) {
            return DecodeResult(words: words, adjustedThresholdCount: adjustedThresholdCount)
        }

        if let config = try? decoder.decode(ConfigShape.self, from: data) {
            return DecodeResult(words: config.customWords, adjustedThresholdCount: adjustedThresholdCount)
        }

        throw Error.invalidFormat
    }

    /// Encodes a portable dictionary array without app-specific IDs.
    public static func encode(_ words: [CustomWord]) throws -> Data {
        let portableWords = words.map(PortableCustomWord.init)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var data = try encoder.encode(portableWords)
        data.append(Data("\n".utf8))
        return data
    }

    /// Merges imported entries into the current dictionary by normalized match
    /// word. Existing IDs are preserved when an entry is updated.
    public static func merge(_ imported: [CustomWord], into existing: [CustomWord], now: Date = Date()) -> MergeResult {
        var words = existing
        var indicesByWord: [String: Int] = [:]
        for (index, word) in words.enumerated() {
            let key = normalizedWordKey(word.word)
            guard !key.isEmpty else { continue }
            indicesByWord[key] = index
        }

        var addedCount = 0
        var updatedCount = 0
        var skippedCount = 0

        for importedWord in imported {
            let word = importedWord.word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else {
                skippedCount += 1
                continue
            }

            let replacement = importedWord.replacement?.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedWord = CustomWord(
                id: importedWord.id,
                word: word,
                replacement: replacement,
                matchingThreshold: importedWord.matchingThreshold,
                addedAt: importedWord.addedAt,
                tags: importedWord.tags
            )
            let key = normalizedWordKey(word)

            if let index = indicesByWord[key] {
                let existingWord = words[index]
                // An omitted imported replacement leaves the existing one
                // unchanged, while an empty replacement still clears it.
                let updated = CustomWord(
                    id: existingWord.id,
                    word: normalizedWord.word,
                    replacement: normalizedWord.replacement ?? existingWord.replacement,
                    matchingThreshold: normalizedWord.matchingThreshold,
                    addedAt: existingWord.addedAt ?? normalizedWord.addedAt,
                    tags: existingWord.tags + normalizedWord.tags
                )
                if existingWord == updated {
                    skippedCount += 1
                } else {
                    words[index] = updated
                    updatedCount += 1
                }
            } else {
                indicesByWord[key] = words.count
                // Imported app config files carry persistent IDs. A new
                // entry must receive a fresh ID so a renamed existing word
                // cannot collide with an older backup's identifier.
                words.append(
                    CustomWord(
                        word: normalizedWord.word,
                        replacement: normalizedWord.replacement,
                        matchingThreshold: normalizedWord.matchingThreshold,
                        addedAt: normalizedWord.addedAt ?? now,
                        tags: normalizedWord.tags
                    )
                )
                addedCount += 1
            }
        }

        return MergeResult(
            words: words,
            addedCount: addedCount,
            updatedCount: updatedCount,
            skippedCount: skippedCount
        )
    }

    private struct ConfigShape: Decodable {
        let customWords: [CustomWord]

        enum CodingKeys: String, CodingKey {
            case customWords = "custom_words"
        }
    }

    private struct PortableCustomWord: Encodable {
        let word: String
        let replacement: String?
        let matchingThreshold: Double
        let addedAt: String?
        let tags: [String]?

        enum CodingKeys: String, CodingKey {
            case word
            case replacement
            case matchingThreshold = "matching_threshold"
            case addedAt = "added_at"
            case tags
        }

        init(_ word: CustomWord) {
            self.word = word.word
            self.replacement = word.replacement
            self.matchingThreshold = word.matchingThreshold
            self.addedAt = word.addedAt.map(CustomWord.addedAtString(from:))
            self.tags = word.tags.isEmpty ? nil : word.tags
        }
    }

    /// The key two entries share when they are the same word: case and runs of spaces ignored.
    /// The command line finds a word by text with it, so it finds what an import would merge.
    public static func normalizedWordKey(_ word: String) -> String {
        word
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
    }
}
