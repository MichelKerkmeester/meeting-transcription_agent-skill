// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Metadata Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore

@Suite("Custom word metadata")
struct CustomWordMetadataTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let one = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    @Test("A legacy entry decodes with no date and no tags")
    func legacyEntryDecodesWithoutMetadata() throws {
        let word = try JSONDecoder().decode(CustomWord.self, from: Data(#"{"word":"a"}"#.utf8))

        #expect(word.addedAt == nil)
        #expect(word.tags == [])
    }

    @Test("Metadata decodes and its tags are normalized")
    func metadataDecodesAndNormalizes() throws {
        let text = #"{"word":"a","added_at":"2027-01-15T08:00:00Z","tags":[" Client ","client","Food  Drink",""]}"#

        let word = try JSONDecoder().decode(CustomWord.self, from: Data(text.utf8))

        #expect(word.addedAt == t0)
        #expect(word.tags == ["Client", "Food Drink"])
    }

    @Test("Bad metadata is read as absent instead of failing")
    func badMetadataNeverFailsDecoding() throws {
        let texts = [
            #"{"word":"a","added_at":12,"tags":"client"}"#,
            #"{"word":"a","added_at":"yesterday","tags":[1,2]}"#,
            #"{"word":"a","added_at":null,"tags":null}"#,
        ]

        for text in texts {
            let word = try JSONDecoder().decode(CustomWord.self, from: Data(text.utf8))

            #expect(word.addedAt == nil)
            #expect(word.tags == [])
        }

        let listText = #"[{"word":"a","tags":7},{"word":"b","added_at":false}]"#
        let list = try JSONDecoder().decode([CustomWord].self, from: Data(listText.utf8))

        #expect(list.map(\.word) == ["a", "b"])
    }

    @Test("A legacy entry still encodes to the same three keys")
    func legacyEntryEncodesAsBefore() throws {
        let sorted = JSONEncoder()
        sorted.outputFormatting = [.sortedKeys]
        let word = CustomWord(id: one, word: "a", replacement: nil)

        let json = String(decoding: try sorted.encode(word), as: UTF8.self)

        #expect(json == #"{"id":"00000000-0000-0000-0000-000000000001","matching_threshold":0.85,"word":"a"}"#)
    }

    @Test("Metadata encodes as an ISO string and a tag list")
    func metadataEncodesAsStringAndList() throws {
        let rich = CustomWord(
            id: one,
            word: "a",
            replacement: "b",
            addedAt: Date(timeIntervalSince1970: 1_800_000_000.75),
            tags: ["Client"]
        )
        let sorted = JSONEncoder()
        sorted.outputFormatting = [.sortedKeys]

        #expect(rich.addedAt == t0)

        let json = String(decoding: try sorted.encode(rich), as: UTF8.self)
        #expect(
            json
                == #"{"added_at":"2027-01-15T08:00:00Z","id":"00000000-0000-0000-0000-000000000001","matching_threshold":0.85,"replacement":"b","tags":["Client"],"word":"a"}"#
        )

        let decoded = try JSONDecoder().decode(CustomWord.self, from: Data(json.utf8))
        #expect(decoded == rich)
    }

    @Test("A reader with fixed keys writes the entry back without metadata")
    func readerWithFixedKeysDropsMetadata() throws {
        struct PinShaped: Codable {
            var id: UUID
            var word: String
            var replacement: String?
            var matching_threshold: Double
        }

        let text = #"{"added_at":"2027-01-15T08:00:00Z","id":"00000000-0000-0000-0000-000000000001","matching_threshold":0.85,"replacement":"b","tags":["Client"],"word":"a"}"#
        let pin = try JSONDecoder().decode(PinShaped.self, from: Data(text.utf8))
        let sorted = JSONEncoder()
        sorted.outputFormatting = [.sortedKeys]

        let json = String(decoding: try sorted.encode(pin), as: UTF8.self)

        #expect(
            json
                == #"{"id":"00000000-0000-0000-0000-000000000001","matching_threshold":0.85,"replacement":"b","word":"a"}"#
        )
    }

    @Test("A portable export carries metadata only when it is present")
    func portableExportCarriesMetadataOnlyWhenPresent() throws {
        let expected = [
            "[",
            "  {",
            #"    "matching_threshold" : 0.9,"#,
            #"    "replacement" : "muesli","#,
            #"    "word" : "museli""#,
            "  }",
            "]",
        ].joined(separator: "\n") + "\n"

        let plain = [CustomWord(word: "museli", replacement: "muesli", matchingThreshold: 0.9)]
        let plainText = String(decoding: try CustomWordDictionaryCodec.encode(plain), as: UTF8.self)

        #expect(plainText == expected)

        let rich = CustomWord(
            id: one,
            word: "a",
            replacement: "b",
            addedAt: Date(timeIntervalSince1970: 1_800_000_000.75),
            tags: ["Client"]
        )
        let richText = String(decoding: try CustomWordDictionaryCodec.encode([rich]), as: UTF8.self)

        #expect(richText.contains(#""added_at" : "2027-01-15T08:00:00Z""#))
        #expect(richText.contains(#""tags""#))
        #expect(!richText.contains(#""id""#))
    }

    @Test("Portable and config shapes both carry metadata")
    func portableAndConfigShapesCarryMetadata() throws {
        let rich = CustomWord(
            id: one,
            word: "a",
            replacement: "b",
            addedAt: Date(timeIntervalSince1970: 1_800_000_000.75),
            tags: ["Client"]
        )

        let exported = try CustomWordDictionaryCodec.decode(CustomWordDictionaryCodec.encode([rich]))

        #expect(exported.count == 1)
        #expect(exported[0].addedAt == t0)
        #expect(exported[0].tags == ["Client"])
        #expect(exported[0].word == "a")
        #expect(exported[0].replacement == "b")

        let config = #"{"custom_words":[{"word":"a","tags":["t"],"added_at":"2027-01-15T08:00:00Z"}],"other":true}"#
        let configured = try CustomWordDictionaryCodec.decode(Data(config.utf8))

        #expect(configured[0].tags == ["t"])
        #expect(configured[0].addedAt == t0)

        let adjustments = #"[{"word":"a","tags":"x","added_at":5,"matching_threshold":0.99}]"#
        let reported = try CustomWordDictionaryCodec.decodeReportingAdjustments(Data(adjustments.utf8))

        #expect(reported.adjustedThresholdCount == 1)
        #expect(reported.words[0].tags == [])
    }

    @Test("A merge stamps new entries and keeps the metadata of existing ones")
    func mergeStampsNewEntriesAndKeepsExistingMetadata() {
        let x = UUID()
        let existing = [CustomWord(id: x, word: "Muesli", replacement: "Muesli", tags: ["Brand"])]
        let imported = [
            CustomWord(word: " muesli ", replacement: "Muesli", addedAt: t0, tags: ["brand", "Food"]),
            CustomWord(word: "kubernete", replacement: "Kubernetes"),
            CustomWord(word: "dated", replacement: nil, addedAt: t0.addingTimeInterval(-50), tags: ["Old"]),
        ]

        let result = CustomWordDictionaryCodec.merge(imported, into: existing, now: t0.addingTimeInterval(500.9))

        #expect(result.addedCount == 2)
        #expect(result.updatedCount == 1)
        #expect(result.skippedCount == 0)
        #expect(result.words[0].id == x)
        #expect(result.words[0].addedAt == t0)
        #expect(result.words[0].tags == ["Brand", "Food"])
        #expect(result.words[1].addedAt == t0.addingTimeInterval(500))
        #expect(result.words[1].tags == [])
        #expect(result.words[2].addedAt == t0.addingTimeInterval(-50))
        #expect(result.words[2].tags == ["Old"])
    }

    @Test("A legacy reimport leaves the existing metadata alone")
    func legacyReimportKeepsMetadata() {
        let x = UUID()
        let kept = [CustomWord(id: x, word: "a", replacement: nil, addedAt: t0, tags: ["x"])]

        let reimported = CustomWordDictionaryCodec.merge([CustomWord(word: "a", replacement: nil)], into: kept)

        #expect(reimported.skippedCount == 1)
        #expect(reimported.updatedCount == 0)
        #expect(reimported.words == kept)

        let dated = [CustomWord(word: "a", replacement: nil, addedAt: t0.addingTimeInterval(900))]
        let restamped = CustomWordDictionaryCodec.merge(dated, into: kept)

        #expect(restamped.skippedCount == 1)
        #expect(restamped.words[0].addedAt == t0)
    }

    @Test("The matcher gives the same text whatever the metadata says")
    func matcherIgnoresMetadata() {
        let plain = [
            CustomWord(word: "Caivex", replacement: "Caivex"),
            CustomWord(word: "muesli native", replacement: "Muesli Native", matchingThreshold: 0.9),
        ]
        let tagged = [
            CustomWord(
                word: "Caivex",
                replacement: "Caivex",
                matchingThreshold: 0.85,
                addedAt: t0,
                tags: ["Caivex", "muesli"]
            ),
            CustomWord(
                word: "muesli native",
                replacement: "Muesli Native",
                matchingThreshold: 0.9,
                addedAt: t0,
                tags: ["Caivex", "muesli"]
            ),
        ]
        let text = "we talked to caivex, Kvex and museli native today."
        let expected = "we talked to Caivex, Kvex and Muesli Native today."

        #expect(CustomWordMatcher.apply(text: text, customWords: plain) == expected)
        #expect(CustomWordMatcher.apply(text: text, customWords: tagged) == expected)
    }

    @Test("A stamp fills a missing date and nothing else")
    func stampSetsOnlyAMissingDate() {
        let stamped = CustomWord(word: "a", replacement: nil).stamped(at: t0.addingTimeInterval(500.9))
        #expect(stamped.addedAt == t0.addingTimeInterval(500))

        let dated = CustomWord(word: "a", replacement: nil, addedAt: t0)
        #expect(dated.stamped(at: t0.addingTimeInterval(900)).addedAt == t0)

        #expect(CustomWord.normalizedTags(["  a  b ", "A B", "", "c"]) == ["a b", "c"])
    }
}
