// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Capture Confirmed Sample Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// A capture adds evidence for a voice, so a sample a user confirmed has to
/// survive it, whether or not the label's assignment is locked.
@MainActor
@Suite("Speaker capture keeps confirmed samples")
struct SpeakerCaptureConfirmedSampleTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-confirmed-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        transcript: String = "",
        recordingPath: String? = nil
    ) throws -> Int64 {
        try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: transcript,
            formattedNotes: "synthetic notes",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingPath
        )
    }

    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        name: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:\(name)",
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

    /// A confirmed row is what a user taught the store, so a test writes it
    /// directly and keeps its assignment unlocked to reach the case under test.
    private func insertConfirmedSample(
        in store: DictationStore,
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        rawSpeakerID: String,
        personID: String,
        embedding: [Float],
        speechSeconds: Double = 12
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: route,
                speakerLabel: label,
                speakerKey: "\(route.rawValue):\(rawSpeakerID)",
                personID: personID,
                confirmed: true,
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: speechSeconds
            )
        ])
    }

    /// A voice match the user never locked, so only the confirmed sample itself
    /// stands between the label and a new capture.
    private func unlockedAssignment(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String
    ) -> SpeakerAssignment {
        SpeakerAssignment(
            meetingID: meetingID,
            route: route,
            speakerLabel: label,
            personID: personID,
            score: 0.9,
            source: .voice,
            state: .applied,
            locked: false
        )
    }

    /// Four labelled lines twenty seconds apart, so the transcript spans the
    /// whole kept recording the backfill reads.
    private func backfillTranscript() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "HH:mm:ss"
        let labels = ["Speaker 1", "Speaker 2", "Speaker 1", "Speaker 2"]
        return labels.enumerated().map { index, label in
            let stamp = formatter.string(from: meetingStart.addingTimeInterval(Double(index) * 20))
            return "[\(stamp)] \(label): synthetic line \(index + 1)"
        }.joined(separator: "\n")
    }

    /// Two speakers alternate every twenty seconds, and each carries a distinct
    /// voice, so the run stores a print for both labels.
    private func fakeDiarization() -> SpeakerBackfillDiarization {
        (
            segments: [
                (speakerID: "a", start: 0, end: 20),
                (speakerID: "b", start: 20, end: 40),
                (speakerID: "a", start: 40, end: 60),
                (speakerID: "b", start: 60, end: 80),
            ],
            prints: [
                "a": SpeakerPrint(
                    embedding: basisVector(at: 0),
                    speechSeconds: 20,
                    longestStart: 0,
                    longestEnd: 20
                ),
                "b": SpeakerPrint(
                    embedding: basisVector(at: 9),
                    speechSeconds: 20,
                    longestStart: 0,
                    longestEnd: 20
                ),
            ]
        )
    }

    @Test("A capture leaves a confirmed sample on an unlocked label")
    func captureLeavesConfirmedSampleOnUnlockedLabel() throws {
        let store = try makeStore()
        let transcript = systemTranscript
        let meetingID = try makeMeeting(in: store, transcript: transcript)
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        try insertConfirmedSample(
            in: store,
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            rawSpeakerID: "7",
            personID: personA,
            embedding: basisVector(at: 0)
        )
        let assignment = unlockedAssignment(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        try store.upsertSpeakerAssignment(assignment)

        _ = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 7))]),
            config: AppConfig(),
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(saved.count == 1)
        let kept = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept.embedding == basisVector(at: 0))
        #expect(kept.confirmed)
        #expect(kept.personID == personA)
        #expect(kept.route == .system)
        #expect(try store.speakerAssignments(meetingID: meetingID) == [assignment])
    }

    @Test("A capture still stores the other labels beside a confirmed sample")
    func captureStoresOtherLabelsBesideConfirmedSample() throws {
        let store = try makeStore()
        let transcript = systemTranscript
        let meetingID = try makeMeeting(in: store, transcript: transcript)
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        try insertConfirmedSample(
            in: store,
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            rawSpeakerID: "7",
            personID: personA,
            embedding: basisVector(at: 0)
        )
        let assignment = unlockedAssignment(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        try store.upsertSpeakerAssignment(assignment)

        _ = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: systemRoutes(prints: [
                "7": print(embedding: basisVector(at: 7)),
                "3": print(embedding: basisVector(at: 6)),
            ]),
            config: AppConfig(),
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(saved.count == 2)
        let kept = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept.embedding == basisVector(at: 0))
        #expect(kept.confirmed)
        #expect(kept.personID == personA)
        let second = try #require(saved.first { $0.speakerLabel == "Speaker 2" })
        #expect(second.embedding == basisVector(at: 6))
        #expect(second.confirmed == false)
        #expect(second.personID == nil)
        #expect(second.route == .system)
        #expect(second.speakerKey == "system:3")
        #expect(try store.speakerAssignments(meetingID: meetingID) == [assignment])
    }

    @Test("A backfill leaves a confirmed sample on an unlocked label")
    func backfillLeavesConfirmedSampleOnUnlockedLabel() async throws {
        let store = try makeStore()
        let path = "/tmp/synthetic-recording-1.m4a"
        let meetingID = try makeMeeting(in: store, transcript: backfillTranscript(), recordingPath: path)
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        try insertConfirmedSample(
            in: store,
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            rawSpeakerID: "a",
            personID: personA,
            embedding: basisVector(at: 0),
            speechSeconds: 20
        )
        let assignment = unlockedAssignment(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: personA
        )
        try store.upsertSpeakerAssignment(assignment)

        let fake = fakeDiarization()
        let service = SpeakerBackfillService(
            store: store,
            config: { AppConfig() },
            diarize: { _ in fake },
            fileExists: { _ in true }
        )
        let candidate = SpeakerBackfillCandidate(
            meetingID: meetingID,
            title: "synthetic",
            recordingURL: URL(fileURLWithPath: path)
        )

        let report = try await service.run([candidate], batchID: "batch-confirmed")

        #expect(report.cancelled == false)
        #expect(report.reviewedMeetingIDs == [meetingID])
        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        let kept = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept.embedding == basisVector(at: 0))
        #expect(kept.confirmed)
        #expect(kept.personID == personA)
        #expect(kept.route == .mixed)
        let second = try #require(saved.first { $0.speakerLabel == "Speaker 2" })
        #expect(second.embedding == basisVector(at: 9))
        #expect(second.confirmed == false)
        #expect(second.route == .mixed)
        #expect(try store.speakerAssignments(meetingID: meetingID) == [assignment])
    }
}
