// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Layer Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker name layer")
struct SpeakerNameLayerTests {

    // Newline count stands in for line count, so a name that adds a break shows up.
    private func newlineCount(_ text: String) -> Int {
        text.filter { $0 == "\n" }.count
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-name-layer-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore) throws -> Int64 {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        return try store.insertMeeting(
            title: "Synthetic",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(120),
            rawTranscript: "[10:00:01] Speaker 1: synthetic line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    @Test("A numbered speaker prefix resolves to the mapped name")
    func numberedPrefixResolves() {
        let names = ["Speaker 1": "Person A"]
        let input = "[10:00:01] Speaker 1: synthetic line one"
        let expected = "[10:00:01] Person A: synthetic line one"
        #expect(SpeakerNameLayer.resolve(transcript: input, names: names) == expected)
    }

    @Test("A local speaker prefix resolves to the mapped name")
    func localSpeakerPrefixResolves() {
        let names = ["Local speaker 2": "Person B"]
        let input = "[10:00:02] Local speaker 2: synthetic line two"
        let expected = "[10:00:02] Person B: synthetic line two"
        #expect(SpeakerNameLayer.resolve(transcript: input, names: names) == expected)
    }

    @Test("A line without a timestamp resolves")
    func lineWithoutTimestampResolves() {
        let names = ["Speaker 1": "Person A"]
        let result = SpeakerNameLayer.resolve(transcript: "Speaker 1: synthetic", names: names)
        #expect(result == "Person A: synthetic")
    }

    @Test("A label inside a sentence stays untouched")
    func labelInsideSentenceStays() {
        let names = ["Speaker 1": "Person A", "Speaker 2": "Person B"]
        let opened = "[10:00:03] Speaker 1: as Speaker 2 said"
        #expect(SpeakerNameLayer.resolve(transcript: opened, names: names)
            == "[10:00:03] Person A: as Speaker 2 said")
        let quoted = "[10:00:04] Others: Speaker 1: quoted"
        #expect(SpeakerNameLayer.resolve(transcript: quoted, names: names) == quoted)
    }

    @Test("A reserved label stays even when the map names it")
    func reservedLabelStays() throws {
        for label in ["You", "Others", "Multiple speakers", "Unknown speaker"] {
            // A reserved label is no numbered speaker, so only the reserved set
            // keeps a name off it.
            #expect(SpeakerVoiceprintMatcher.reservedLabels.contains(label))
            let names = [label: "Person A"]
            let line = "[10:00:09] \(label): synthetic line"
            #expect(SpeakerNameLayer.resolve(transcript: line, names: names) == line)
            #expect(SpeakerNameLayer.displayName(for: label, names: names) == label)
        }

        // The assignment path refuses a reserved label while it accepts a
        // numbered one, so a reserved label can never carry a person.
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
        #expect(throws: SpeakerAssignmentError.reservedLabel) {
            try service.assign(meetingID: meetingID, route: .system, label: "Others", personID: "person-a")
        }
        try service.assign(meetingID: meetingID, route: .system, label: "Speaker 1", personID: "person-a")
        let saved = try store.speakerAssignments(meetingID: meetingID)
        #expect(saved.contains { $0.speakerLabel == "Speaker 1" && $0.state == .applied })
        #expect(!saved.contains { $0.speakerLabel == "Others" })
    }

    @Test("An unknown label stays")
    func unknownLabelStays() {
        let names = ["Speaker 9": "Person A"]
        let input = "[10:00:05] Speaker 1: synthetic"
        #expect(SpeakerNameLayer.resolve(transcript: input, names: names) == input)
        let otherNumber = "[10:00:10] Speaker 12: synthetic"
        #expect(SpeakerNameLayer.resolve(transcript: otherNumber, names: ["Speaker 1": "Person A"])
            == otherNumber)
    }

    @Test("An empty map returns the input byte for byte")
    func emptyMapReturnsInput() {
        let input = "[10:00:01] Speaker 1: synthetic one\r\n\r\n[10:00:02] Speaker 2: synthetic two\n"
        let result = SpeakerNameLayer.resolve(transcript: input, names: [:])
        #expect(result == input)
        #expect(Array(result.utf8) == Array(input.utf8))
    }

    @Test("A multi-line transcript keeps every untouched byte")
    func multiLineTranscriptKeepsBytes() {
        let names = ["Speaker 1": "Person A", "Speaker 2": "Person B"]
        let input = "[10:00:01] Speaker 1: synthetic one\n"
            + "\n"
            + "[10:00:02] Speaker 2: synthetic two\n"
            + "[10:00:03] Speaker 1: synthetic three\n"
        let expected = "[10:00:01] Person A: synthetic one\n"
            + "\n"
            + "[10:00:02] Person B: synthetic two\n"
            + "[10:00:03] Person A: synthetic three\n"
        #expect(SpeakerNameLayer.resolve(transcript: input, names: names) == expected)
    }

    @Test("A carriage-return transcript renames both lines and keeps every break")
    func carriageReturnTranscriptRenamesBothLines() {
        let names = ["Speaker 1": "Person A", "Speaker 2": "Person B"]
        let input = "[10:00:11] Speaker 1: synthetic one\r\n[10:00:12] Speaker 2: synthetic two\r\n"
        let expected = "[10:00:11] Person A: synthetic one\r\n[10:00:12] Person B: synthetic two\r\n"
        let result = SpeakerNameLayer.resolve(transcript: input, names: names)
        #expect(result == expected)
        // A carriage return and its line feed are one character, so a lost return shows here.
        #expect(result.filter { $0 == "\r\n" }.count == input.filter { $0 == "\r\n" }.count)
        #expect(result.replacingOccurrences(of: "\r\n", with: "").filter { $0 == "\n" }.isEmpty)
    }

    @Test("A name with a line break or padding is cleaned")
    func nameIsCleaned() {
        let names = ["Speaker 1": "  Person\nA  "]
        #expect(SpeakerNameLayer.displayName(for: "Speaker 1", names: names) == "Person A")
        let input = "[10:00:01] Speaker 1: synthetic one\n[10:00:02] Speaker 1: synthetic two\n"
        let result = SpeakerNameLayer.resolve(transcript: input, names: names)
        #expect(result == "[10:00:01] Person A: synthetic one\n[10:00:02] Person A: synthetic two\n")
        #expect(newlineCount(result) == newlineCount(input))
        let spacesOnly = ["Speaker 1": "   "]
        #expect(SpeakerNameLayer.displayName(for: "Speaker 1", names: spacesOnly) == "Speaker 1")
    }

    @Test("A label that is not exact stays")
    func inexactLabelStays() {
        let names = ["Speaker 1": "Person A"]
        let lines = [
            "[10:00:06]  Speaker 1: x",
            "[10:00:07] speaker 1: x",
            "[10:00:08] Speaker 1 : x",
        ]
        for line in lines {
            #expect(SpeakerNameLayer.resolve(transcript: line, names: names) == line)
        }
    }
}
