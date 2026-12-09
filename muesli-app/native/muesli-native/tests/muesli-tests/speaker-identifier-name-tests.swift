// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identifier Name Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("A stored identifier never stands in for a speaker name", .serialized)
struct SpeakerIdentifierNameTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let phoneNumber = "+31 6 12345678"

    // Built from pieces, so no text in this file reads as an address.
    private var addressName: String {
        let atSign = String(UnicodeScalar(UInt8(64)))
        return "synthetic-user" + atSign + "synthetic-host"
    }

    // Digits built from scalar values, so this file holds ASCII text only.
    private func decimalDigitPieces(_ range: ClosedRange<UInt32>) -> [String] {
        var pieces: [String] = []
        for value in range {
            guard let scalar = UnicodeScalar(value) else { continue }
            pieces.append(String(Character(scalar)))
        }
        return pieces
    }

    // A fullwidth number, its digit groups joined by ASCII hyphens.
    private var fullwidthNumber: String {
        let pieces = decimalDigitPieces(0xFF10...0xFF19)
        return pieces[0..<3].joined() + "-" + pieces[3..<6].joined() + "-" + pieces[6..<10].joined()
    }

    // An Arabic-Indic number, the shape a phone contact's name can take.
    private var arabicIndicNumber: String {
        decimalDigitPieces(0x0660...0x0669).joined()
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-identifier-name-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore) throws -> Int64 {
        try store.insertMeeting(
            title: "Synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: "[10:00:01] Speaker 1: synthetic line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    // The lookup leaves the query empty, because a number is no text to search a name with.
    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        identifier: String,
        name: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: "")
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private func makeNaming(displayNames: [String: String]) -> LiveSpeakerNaming {
        LiveSpeakerNaming(
            people: [
                SpeakerVoiceprintMatcher.PersonSamples(
                    personID: "person-a",
                    samples: [
                        SpeakerVoiceprintMatcher.PersonSamples.Sample(
                            embedding: basisVector(at: 0),
                            modelKey: SpeakerVoiceprintModel.currentKey,
                            speechSeconds: 20
                        )
                    ]
                )
            ],
            displayNames: displayNames,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(),
            config: LiveSpeakerConfig()
        )
    }

    /// Feeds three two-second chunks of one voice, the count the live grouper
    /// needs before it can name that voice.
    private func nameChunks(_ naming: LiveSpeakerNaming, embedding: [Float]) async -> [String?] {
        var outcomes: [String?] = []
        for index in 0..<3 {
            let start = Double(index) * 2
            let outcome = await naming.nameChunk(
                segmentIDs: [UUID()],
                range: start...(start + 2),
                embed: { embedding }
            )
            outcomes.append(outcome)
        }
        return outcomes
    }

    @Test("An address or a phone number is no name")
    func identifierIsNotAName() {
        let identifiers = [
            addressName,
            "+31 6 12345678",
            "(555) 010-9999",
            "06-12345678",
            "5551234",
            fullwidthNumber,
            arabicIndicNumber
        ]
        for identifier in identifiers {
            #expect(SpeakerNameLayer.isIdentifierNotName(identifier), "\(identifier) is an identifier")
        }

        // A letter keeps a value a name, and separators without a digit are no identifier either.
        let names = ["Person A", "3M", "Room 5", "Unit 12 West", "Zoe 2", "R2-D2", "-", "()", "", "   "]
        for name in names {
            #expect(!SpeakerNameLayer.isIdentifierNotName(name), "\(name) is a name")
        }
    }

    @Test("Every digit of a Unicode decimal set counts as a digit")
    func everyUnicodeDecimalDigitCounts() {
        let sets = [
            decimalDigitPieces(0xFF10...0xFF19),
            decimalDigitPieces(0x0660...0x0669)
        ]
        for pieces in sets {
            let number = pieces.joined()
            #expect(SpeakerNameLayer.isIdentifierNotName(number), "A run of decimal digits is an identifier")
            for piece in pieces {
                #expect(SpeakerNameLayer.isIdentifierNotName(piece), "One decimal digit is an identifier")
            }
            #expect(
                SpeakerNameLayer.isIdentifierNotName("555-" + number),
                "ASCII and non-ASCII digits make one number"
            )
        }

        // A letter in the same script keeps the value a name.
        let fullwidthLetter = "\u{FF3A}"
        #expect(!SpeakerNameLayer.isIdentifierNotName(fullwidthLetter), "A fullwidth letter is no digit")
        #expect(
            !SpeakerNameLayer.isIdentifierNotName(fullwidthLetter + fullwidthNumber),
            "Digits beside a letter are no identifier"
        )
    }

    @Test("A stored identifier leaves the label in place")
    func identifierLeavesTheLabel() {
        #expect(SpeakerNameLayer.displayName(for: "Speaker 1", names: ["Speaker 1": "5551234"]) == "Speaker 1")
        #expect(SpeakerNameLayer.displayName(for: "Speaker 1", names: ["Speaker 1": addressName]) == "Speaker 1")
        #expect(SpeakerNameLayer.displayName(for: "Speaker 1", names: ["Speaker 1": "Person A"]) == "Person A")
    }

    @Test("A phone-named label keeps its line while a named label is rewritten")
    func phoneNameNeverReachesTheTranscript() {
        let transcript = "[10:00:01] Speaker 1: synthetic one\n[10:00:02] Speaker 2: synthetic two"
        let result = SpeakerNameLayer.resolve(
            transcript: transcript,
            names: ["Speaker 1": phoneNumber, "Speaker 2": "Person B"]
        )

        let expected = "[10:00:01] Speaker 1: synthetic one\n[10:00:02] Person B: synthetic two"
        #expect(result == expected)
        #expect(!result.contains(phoneNumber))
    }

    @Test("A live name that is only an identifier never shows")
    func liveNameIsNeverAnIdentifier() async {
        let embedding = basisVector(at: 0)

        let phoneNaming = makeNaming(displayNames: ["person-a": "5551234"])
        let phoneOutcomes = await nameChunks(phoneNaming, embedding: embedding)
        #expect(phoneOutcomes.allSatisfy { $0 == nil })
        let phoneNamedCount = await phoneNaming.namedSegmentCount
        #expect(phoneNamedCount == 0)

        let addressNaming = makeNaming(displayNames: ["person-a": addressName])
        let addressOutcomes = await nameChunks(addressNaming, embedding: embedding)
        #expect(addressOutcomes.allSatisfy { $0 == nil })

        // The same chunks name the voice, so only the identifier rule hides the names above.
        let namedNaming = makeNaming(displayNames: ["person-a": "Person A"])
        let namedOutcomes = await nameChunks(namedNaming, embedding: embedding)
        #expect(namedOutcomes[0] == nil)
        #expect(namedOutcomes[1] == nil)
        #expect(namedOutcomes[2] == "Person A")
    }

    @Test("The store still returns the stored number")
    func storeReturnsTheStoredNumber() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let phone = "5551234"
        let phonePerson = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:phone",
            name: phone
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: phonePerson)

        let names = try store.speakerDisplayNames(meetingID: meetingID)

        #expect(names == ["Speaker 1": phone])
    }
}
