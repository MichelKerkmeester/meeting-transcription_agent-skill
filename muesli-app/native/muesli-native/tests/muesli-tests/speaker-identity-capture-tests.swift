// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Capture Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("Speaker identity capture")
struct SpeakerIdentityCaptureTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-capture-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String = "Speakers") throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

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
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    /// A unit vector whose cosine with the first basis axis is the requested score.
    private func blend(similarity: Float) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[0] = similarity
        values[1] = (1 - similarity * similarity).squareRoot()
        return values
    }

    private var diarizationSegments: [TimedSpeakerSegment] {
        [
            TimedSpeakerSegment(
                speakerId: "7",
                embedding: [],
                startTimeSeconds: 0,
                endTimeSeconds: 5,
                qualityScore: 1
            ),
            TimedSpeakerSegment(
                speakerId: "3",
                embedding: [],
                startTimeSeconds: 5,
                endTimeSeconds: 10,
                qualityScore: 1
            ),
        ]
    }

    private var speechSegments: [SpeechSegment] {
        [
            SpeechSegment(start: 0.5, end: 4.5, text: "Synthetic one"),
            SpeechSegment(start: 5.5, end: 9.5, text: "Synthetic two"),
        ]
    }

    // Two in-room voices with enough speech each to stay separate local speakers.
    private var localMicDiarizationSegments: [TimedSpeakerSegment] {
        [
            TimedSpeakerSegment(
                speakerId: "local-7",
                embedding: [],
                startTimeSeconds: 0,
                endTimeSeconds: 6,
                qualityScore: 1
            ),
            TimedSpeakerSegment(
                speakerId: "local-3",
                embedding: [],
                startTimeSeconds: 6,
                endTimeSeconds: 12,
                qualityScore: 1
            ),
        ]
    }

    private var localMicSpeechSegments: [SpeechSegment] {
        [
            SpeechSegment(start: 0.5, end: 5.5, text: "Synthetic one"),
            SpeechSegment(start: 6.5, end: 11.5, text: "Synthetic two"),
        ]
    }

    private var systemTranscript: String {
        TranscriptFormatter.merge(
            micSegments: [],
            systemSegments: speechSegments,
            diarizationSegments: diarizationSegments,
            meetingStart: meetingStart
        )
    }

    private func print(embedding: [Float]) -> SpeakerPrint {
        SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
    }

    private func systemRoutes(prints: [String: SpeakerPrint]) -> [SpeakerRoutePrints] {
        [SpeakerRoutePrints(route: .system, prints: prints, segments: diarizationSegments)]
    }

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(person: String, embedding: [Float], in store: DictationStore) throws -> String {
        let meetingID = try makeMeeting(in: store, title: "Teaching")
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:\(person)",
            name: person
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    @Test("stored labels match the formatted transcript")
    func storedLabelsMatchTranscript() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let transcript = systemTranscript

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: systemRoutes(prints: [
                "7": print(embedding: basisVector(at: 5)),
                "3": print(embedding: basisVector(at: 6)),
            ]),
            config: AppConfig(),
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(result.storedPrints == 2)
        #expect(Set(saved.map(\.speakerLabel)) == Set(["Speaker 1", "Speaker 2"]))
        #expect(saved.allSatisfy { $0.speakerLabel.hasPrefix("Speaker ") })
        let shown = SpeakerIdentityCapture.transcriptLabels(in: transcript)
        #expect(saved.allSatisfy { shown.contains($0.speakerLabel) })
        // The label has to open a line of the transcript as written, so the check
        // does not read the transcript back through the parser that produced it.
        #expect(saved.allSatisfy { transcript.contains("\($0.speakerLabel): ") })
        let first = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(first.speakerKey == "system:7")
        let map = SpeakerIdentityCapture.labelMap(
            for: SpeakerRoutePrints(route: .system, prints: [:], segments: diarizationSegments)
        )
        #expect(map == ["7": "Speaker 1", "3": "Speaker 2"])
    }

    @Test("a print whose label is not in the transcript is dropped")
    func printWithoutTranscriptLabelIsDropped() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let firstLine = try #require(systemTranscript.split(separator: "\n").first)
        let transcript = String(firstLine)

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: systemRoutes(prints: [
                "7": print(embedding: basisVector(at: 5)),
                "3": print(embedding: basisVector(at: 6)),
                "9": print(embedding: basisVector(at: 7)),
            ]),
            config: AppConfig(),
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(result.storedPrints == 1)
        #expect(saved.map(\.speakerLabel) == ["Speaker 1"])
    }

    @Test("default config stores prints and applies a name at the automatic floor")
    func defaultConfigAppliesAutomaticName() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: AppConfig(),
            store: store
        )

        #expect(result.storedPrints == 1)
        #expect(result.applied == 1)
        #expect(result.suggested == 0)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.count == 1)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.personID == personA)
        #expect(assignment.state == .applied)
        #expect(assignment.source == .voice)
        #expect(assignment.locked == false)

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        let stored = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(stored.personID == nil)
        #expect(stored.confirmed == false)
    }

    @Test("a score between the floors writes suggested")
    func scoreBetweenFloorsSuggests() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: blend(similarity: 0.55))]),
            config: AppConfig(),
            store: store
        )

        #expect(result.suggested == 1)
        #expect(result.applied == 0)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.state == .suggested)
        #expect(assignment.personID == personA)
    }

    @Test("voice memory off stores nothing")
    func voiceMemoryOffStoresNothing() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: config,
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(result == SpeakerIdentityCapture.Result.empty)
        #expect(saved.isEmpty)
        #expect(assignments.isEmpty)
    }

    @Test("a locked label is untouched")
    func lockedLabelIsUntouched() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personB
        )

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: AppConfig(),
            store: store
        )

        #expect(result == SpeakerIdentityCapture.Result.empty)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.count == 1)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.personID == personB)
        #expect(assignment.source == .user)
        #expect(assignment.locked)
        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(saved.isEmpty)
    }

    @Test("automatic naming off writes suggested above the automatic floor")
    func automaticNamingOffSuggests() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        var config = AppConfig()
        config.speakerAutoNamingEnabled = false

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: config,
            store: store
        )

        #expect(result.applied == 0)
        #expect(result.suggested == 1)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.state == .suggested)
    }

    @Test("an import route labels like system audio")
    func importRouteLabelsLikeSystemAudio() {
        let systemMap = SpeakerIdentityCapture.labelMap(
            for: SpeakerRoutePrints(route: .system, prints: [:], segments: diarizationSegments)
        )
        let mixedMap = SpeakerIdentityCapture.labelMap(
            for: SpeakerRoutePrints(route: .mixed, prints: [:], segments: diarizationSegments)
        )
        let microphoneMap = SpeakerIdentityCapture.labelMap(
            for: SpeakerRoutePrints(route: .microphone, prints: [:], segments: [])
        )

        #expect(systemMap == ["7": "Speaker 1", "3": "Speaker 2"])
        #expect(mixedMap == systemMap)
        #expect(microphoneMap.isEmpty)
    }

    @Test("two local voices on the microphone route take the formatter's local labels")
    func microphoneRouteLabelsTwoLocalVoices() {
        let map = SpeakerIdentityCapture.labelMap(
            for: SpeakerRoutePrints(
                route: .microphone,
                prints: [:],
                segments: localMicDiarizationSegments
            )
        )
        let formatted = TranscriptFormatter.merge(
            micSegments: localMicSpeechSegments,
            systemSegments: [],
            diarizationSegments: nil,
            micDiarizationSegments: localMicDiarizationSegments,
            meetingStart: meetingStart
        )
        let shown = SpeakerIdentityCapture.transcriptLabels(in: formatted)

        #expect(map == ["local-7": "Local speaker 1", "local-3": "Local speaker 2"])
        #expect(Set(map.values) == shown)
    }

    @Test("an import capture stores its prints with route mixed")
    func importCaptureStoresMixedRoutePrints() throws {
        #expect(AppConfig().speakerVoiceMemoryEnabled)
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let transcript = AudioFileImportController.formatTranscriptWithSpeakers(
            transcription: SpeechTranscriptionResult(
                text: "Synthetic one Synthetic two",
                segments: speechSegments
            ),
            diarizationSegments: diarizationSegments,
            meetingStart: meetingStart
        )
        let routes = [
            SpeakerRoutePrints(
                route: .mixed,
                prints: [
                    "7": print(embedding: basisVector(at: 5)),
                    "3": print(embedding: basisVector(at: 6)),
                ],
                segments: diarizationSegments
            )
        ]

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(result.storedPrints == 2)
        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(Set(saved.map(\.speakerLabel)) == Set(["Speaker 1", "Speaker 2"]))
        #expect(saved.allSatisfy { $0.route == .mixed })
        #expect(saved.allSatisfy { $0.speakerKey.hasPrefix("mixed:") })
        let first = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(first.speakerKey == "mixed:7")
        #expect(saved.allSatisfy { $0.route != .system && $0.route != .microphone })
        let shown = SpeakerIdentityCapture.transcriptLabels(in: transcript)
        #expect(saved.allSatisfy { shown.contains($0.speakerLabel) })
    }

    @Test("an import capture names a known voice on route mixed")
    func importCaptureNamesKnownVoiceOnMixedRoute() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let transcript = AudioFileImportController.formatTranscriptWithSpeakers(
            transcription: SpeechTranscriptionResult(
                text: "Synthetic one Synthetic two",
                segments: speechSegments
            ),
            diarizationSegments: diarizationSegments,
            meetingStart: meetingStart
        )
        let routes = [
            SpeakerRoutePrints(
                route: .mixed,
                prints: [
                    "7": print(embedding: basisVector(at: 0)),
                    "3": print(embedding: basisVector(at: 6)),
                ],
                segments: diarizationSegments
            )
        ]

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(result.applied == 1)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.personID == personA)
        #expect(assignment.route == .mixed)
        #expect(assignment.source == .voice)
        #expect(assignment.state == .applied)
        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        let stored = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(stored.route == .mixed)
    }
}
