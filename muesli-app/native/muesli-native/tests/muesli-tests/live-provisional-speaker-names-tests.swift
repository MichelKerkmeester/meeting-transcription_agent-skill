// ───────────────────────────────────────────────────────────────
// MODULE: Live Provisional Speaker Names Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@MainActor @Suite("Live provisional speaker names") struct LiveProvisionalSpeakerNamesTests {

    // The source stamps lines with the Gregorian calendar in the current zone, so a segment five
    // seconds into the day reads 00:00:05 in every zone.
    private let meetingStart = Calendar(identifier: .gregorian)
        .startOfDay(for: Date(timeIntervalSince1970: 1_775_000_000))

    private func segment(_ start: Double, _ text: String) -> SpeechSegment {
        SpeechSegment(start: start, end: start + 2, text: text)
    }

    private func line(_ stamp: String, _ speaker: String, _ text: String) throws -> TranscriptChatMessage {
        try #require(TranscriptChatMessage.messages(from: "[\(stamp)] \(speaker): \(text)").first)
    }

    @Test("a recorded name is read back for its Others line")
    func recordedNameIsRead() throws {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "First line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )

        let key = LiveProvisionalSpeakerNames.key(timestamp: "00:00:05", text: "First line")
        #expect(names.name(for: try line("00:00:05", "Others", "First line")) == "Person A")
        #expect(names.namesByLine.count == 1)
        #expect(names.namesByLine[key] == "Person A")
    }

    @Test("a line without a name reads nil so the bubble keeps its plain label")
    func unnamedLineReadsNil() throws {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "First line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )

        #expect(names.name(for: try line("00:00:09", "Others", "Second line")) == nil)
        #expect(names.name(for: try line("00:00:06", "Others", "First line")) == nil)
        #expect(names.name(for: try line("00:00:05", "You", "First line")) == nil)
        #expect(names.name(for: try line("00:00:05", "others", "First line")) == "Person A")
    }

    @Test("an empty segment records nothing")
    func emptySegmentRecordsNothing() {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "   ")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )

        #expect(names.namesByLine.isEmpty)
    }

    @Test("clear drops every name, as the stop path does")
    func clearDropsEveryName() throws {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "First line"), segment(9, "Second line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )
        #expect(names.namesByLine.count == 2)

        names.clear()
        #expect(names.namesByLine.isEmpty)
        #expect(names.name(for: try line("00:00:05", "Others", "First line")) == nil)

        names.clear()
        #expect(names.namesByLine.isEmpty)
    }

    @Test("a later name for the same line replaces the earlier one")
    func laterNameWins() throws {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "First line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )
        names.record(
            segments: [segment(5, "First line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person B"
        )

        #expect(names.name(for: try line("00:00:05", "Others", "First line")) == "Person B")
        #expect(names.namesByLine.count == 1)
    }

    @Test("the map holds display names and never a voice vector")
    func mapHoldsNoVectors() {
        let names = LiveProvisionalSpeakerNames()
        names.record(
            segments: [segment(5, "First line")],
            meetingStart: meetingStart,
            customWords: [],
            name: "Person A"
        )

        let stored: [String: String] = names.namesByLine
        #expect(Set(stored.values) == ["Person A"])

        // The observation macro keeps a registrar beside the map, so the check reads the property
        // the type stores for itself.
        let storedTypes: [ObjectIdentifier] = Mirror(reflecting: names).children
            .filter { !($0.label ?? "").hasSuffix("observationRegistrar") }
            .map { ObjectIdentifier(type(of: $0.value)) }
        #expect(storedTypes == [ObjectIdentifier([String: String].self)])
    }
}
