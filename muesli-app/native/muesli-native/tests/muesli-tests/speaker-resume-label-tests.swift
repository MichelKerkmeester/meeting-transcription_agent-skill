// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Resume Label Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// A resumed session numbers its speakers from 1, so its labels have to be set
/// apart from the earlier session's before the two transcripts are joined.
@MainActor
@Suite("Speaker resume labels")
struct SpeakerResumeLabelTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-resume-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        return store
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private func speakerPrint(embedding: [Float]) -> SpeakerPrint {
        SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
    }

    /// One session's transcript with the prints behind the labels it shows, in
    /// the order the diarizer first heard each voice.
    private func makeSession(
        _ speakers: [(id: String, embedding: [Float])]
    ) -> (transcript: String, routes: [SpeakerRoutePrints]) {
        let diarization = speakers.enumerated().map { index, speaker in
            TimedSpeakerSegment(
                speakerId: speaker.id,
                embedding: [],
                startTimeSeconds: Float(index) * 5,
                endTimeSeconds: Float(index) * 5 + 5,
                qualityScore: 1
            )
        }
        let speech = speakers.enumerated().map { index, _ in
            SpeechSegment(
                start: Double(index) * 5 + 0.5,
                end: Double(index) * 5 + 4.5,
                text: "Synthetic line \(index + 1)"
            )
        }
        var prints: [String: SpeakerPrint] = [:]
        for speaker in speakers {
            prints[speaker.id] = speakerPrint(embedding: speaker.embedding)
        }
        let transcript = TranscriptFormatter.merge(
            micSegments: [],
            systemSegments: speech,
            diarizationSegments: diarization,
            meetingStart: meetingStart
        )
        return (transcript, [SpeakerRoutePrints(route: .system, prints: prints, segments: diarization)])
    }

    private func makeResult(
        _ session: (transcript: String, routes: [SpeakerRoutePrints])
    ) -> MeetingSessionResult {
        MeetingSessionResult(
            title: "synthetic",
            originalTitle: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            durationSeconds: 60,
            rawTranscript: session.transcript,
            formattedNotes: "synthetic notes",
            retainedRecordingURL: nil,
            retainedRecordingError: nil,
            systemRecordingURL: nil,
            templateSnapshot: MeetingTemplates.auto.snapshot,
            speakerRoutePrints: session.routes
        )
    }

    /// The flow the app runs when a stopped session resumes a saved meeting.
    private func runResumeFlow(
        _ session: MeetingSessionResult,
        meetingID: Int64,
        prior: String,
        config: AppConfig,
        store: DictationStore
    ) throws -> (apart: MeetingSessionResult, combined: String, shown: String) {
        let apart = SpeakerResumeLabels.setApart(
            session,
            meetingID: meetingID,
            prior: prior,
            config: config,
            store: store
        )
        let combined = MeetingResumePolicy.combinedResumeTranscript(prior: prior, new: apart.rawTranscript)
        let merged = apart.overriding(rawTranscript: combined, formattedNotes: "notes")
        _ = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: merged.rawTranscript,
            routes: merged.speakerRoutePrints,
            config: config,
            store: store
        )
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        let shown = SpeakerNameLayer.resolve(transcript: combined, names: names)
        return (apart, combined, shown)
    }

    private func parts(of combined: String) throws -> (prior: String, resumed: String) {
        let pieces = combined.components(separatedBy: MeetingResumePolicy.resumeSeparator)
        try #require(pieces.count == 2)
        return (pieces[0], pieces[1])
    }

    private func transcriptLines(_ text: String) -> [String] {
        text
            .components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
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

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(person: String, embedding: [Float], in store: DictationStore) throws -> String {
        let meetingID = try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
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
                speakerKey: "system:1",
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

    /// A completed meeting whose two speaker labels already carry names and prints.
    private func seedPriorMeeting(in store: DictationStore) throws -> (meetingID: Int64, transcript: String) {
        let session = makeSession([
            (id: "7", embedding: basisVector(at: 0)),
            (id: "3", embedding: basisVector(at: 5)),
        ])
        let meetingID = try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            rawTranscript: session.transcript,
            formattedNotes: "earlier notes",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "person-a"
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                embedding: basisVector(at: 0),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                speakerKey: "system:3",
                embedding: basisVector(at: 5),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personB,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )
        return (meetingID, session.transcript)
    }

    private func unnumberedTranscript() -> String {
        TranscriptFormatter.merge(
            micSegments: [SpeechSegment(start: 0.5, end: 4.5, text: "Synthetic one")],
            systemSegments: [SpeechSegment(start: 5.5, end: 9.5, text: "Synthetic two")],
            meetingStart: meetingStart
        )
    }

    @Test("A resumed session's other voice never renames the earlier session's label")
    func otherVoiceNeverRenamesEarlierLabel() throws {
        let store = try makeStore()
        let (meetingID, prior) = try seedPriorMeeting(in: store)
        _ = try teach(person: "person-c", embedding: basisVector(at: 10), in: store)
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = true
        config.speakerAutoNamingEnabled = true
        let session = makeResult(makeSession([
            (id: "11", embedding: basisVector(at: 11)),
            (id: "12", embedding: basisVector(at: 10)),
        ]))

        let (_, _, shown) = try runResumeFlow(
            session,
            meetingID: meetingID,
            prior: prior,
            config: config,
            store: store
        )

        let shownParts = try parts(of: shown)
        #expect(shownParts.prior.contains("person-a:"))
        #expect(shownParts.prior.contains("person-b:"))
        #expect(!shownParts.prior.contains("person-c"))
        #expect(shownParts.resumed.contains("Speaker 3:"))
        #expect(shownParts.resumed.contains("person-c:"))
        #expect(!shownParts.resumed.contains("person-a"))
        #expect(!shownParts.resumed.contains("person-b"))
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 2"] == "person-b")
    }

    @Test("A resumed session's same voice keeps the earlier label and its name")
    func sameVoiceKeepsEarlierLabelAndName() throws {
        let store = try makeStore()
        let (meetingID, prior) = try seedPriorMeeting(in: store)
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = true
        config.speakerAutoNamingEnabled = true
        let session = makeResult(makeSession([
            (id: "11", embedding: basisVector(at: 5)),
            (id: "12", embedding: basisVector(at: 0)),
        ]))

        let (apart, _, shown) = try runResumeFlow(
            session,
            meetingID: meetingID,
            prior: prior,
            config: config,
            store: store
        )

        let apartLines = transcriptLines(apart.rawTranscript)
        try #require(apartLines.count == 2)
        #expect(apartLines[0].contains("Speaker 2:"))
        #expect(apartLines[1].contains("Speaker 1:"))

        let shownParts = try parts(of: shown)
        let resumedLines = transcriptLines(shownParts.resumed)
        try #require(resumedLines.count == 2)
        #expect(resumedLines[0].contains("person-b:"))
        #expect(resumedLines[1].contains("person-a:"))
    }

    @Test("Without voice memory a resumed session never shares an earlier label")
    func voiceMemoryOffNeverSharesEarlierLabel() throws {
        let store = try makeStore()
        let (meetingID, prior) = try seedPriorMeeting(in: store)
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false
        config.speakerAutoNamingEnabled = true
        let session = makeResult(makeSession([
            (id: "11", embedding: basisVector(at: 0)),
            (id: "12", embedding: basisVector(at: 5)),
        ]))

        let (apart, _, shown) = try runResumeFlow(
            session,
            meetingID: meetingID,
            prior: prior,
            config: config,
            store: store
        )

        let apartLines = transcriptLines(apart.rawTranscript)
        #expect(apartLines.contains(where: { $0.contains("Speaker 3:") }))
        #expect(apartLines.contains(where: { $0.contains("Speaker 4:") }))

        let shownParts = try parts(of: shown)
        #expect(!shownParts.resumed.contains("person-a"))
        #expect(!shownParts.resumed.contains("person-b"))
    }

    @Test("A resumed session after an unnumbered transcript keeps its labels")
    func unnumberedPriorKeepsLabels() throws {
        let store = try makeStore()
        let prior = unnumberedTranscript()
        let meetingID = try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            rawTranscript: prior,
            formattedNotes: "earlier notes",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = true
        config.speakerAutoNamingEnabled = true
        let session = makeResult(makeSession([(id: "7", embedding: basisVector(at: 0))]))

        let (apart, _, _) = try runResumeFlow(
            session,
            meetingID: meetingID,
            prior: prior,
            config: config,
            store: store
        )

        #expect(apart.rawTranscript == session.rawTranscript)
    }
}
