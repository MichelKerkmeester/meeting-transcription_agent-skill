// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Naming Rule Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("Speaker naming rules", .serialized)
struct SpeakerNamingRuleTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-naming-rule-\(UUID().uuidString).db")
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

    private func print(embedding: [Float]) -> SpeakerPrint {
        SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
    }

    private func voiceprint(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        embedding: [Float]
    ) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            meetingID: meetingID,
            route: route,
            speakerLabel: label,
            speakerKey: "\(route.rawValue):\(label)",
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: 12
        )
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
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: embedding)
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    private func calibrationSample(
        meeting: Int64,
        person: String,
        embedding: [Float],
        speechSeconds: Double
    ) -> SpeakerThresholdCalibration.Sample {
        SpeakerThresholdCalibration.Sample(
            meetingID: meeting,
            personID: person,
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: speechSeconds
        )
    }

    @Test("a name shaped like an email address never enters the transcript")
    func emailShapedNameNeverEntersText() {
        let atSign = String(UnicodeScalar(UInt8(64)))
        let transcript = "[00:00:01] Speaker 1: words"

        let resolved = SpeakerNameLayer.resolve(
            transcript: transcript,
            names: ["Speaker 1": "someone.example.test" + atSign + "example.test"]
        )

        #expect(resolved == transcript)
    }

    @Test("a name with a line separator stays on one line")
    func nameWithLineSeparatorStaysOnOneLine() {
        let transcript = "[00:00:01] Speaker 1: words"

        let resolved = SpeakerNameLayer.resolve(
            transcript: transcript,
            names: ["Speaker 1": "person-a\u{2028}person-b"]
        )

        // The separator becomes a space, so the label and the words stay on one line.
        #expect(resolved == "[00:00:01] person-a person-b: words")
    }

    @Test("a live name shaped like an address is never shown")
    func liveNameShapedLikeAddressIsNeverShown() async {
        let atSign = String(UnicodeScalar(UInt8(64)))
        let addressShapedName = ["person-a", "invalid"].joined(separator: atSign)
        let embedding = basisVector(at: 0)

        let addressNaming = makeNaming(displayNames: ["person-a": addressShapedName])
        let addressOutcomes = await nameChunks(addressNaming, embedding: embedding)
        #expect(addressOutcomes.allSatisfy { $0 == nil })

        // The same chunks name the voice, so only the address check hides it.
        let controlNaming = makeNaming(displayNames: ["person-a": "Person A"])
        let controlOutcomes = await nameChunks(controlNaming, embedding: embedding)
        #expect(controlOutcomes[0] == nil)
        #expect(controlOutcomes[1] == nil)
        #expect(controlOutcomes[2] == "Person A")
    }

    @Test("an unnumbered local speaker label is reserved")
    func unnumberedLocalSpeakerIsReserved() {
        #expect(SpeakerVoiceprintMatcher.reservedLabels.contains("Local speaker"))

        let routes = [
            SpeakerRoutePrints(
                route: .system,
                prints: ["7": print(embedding: basisVector(at: 0))],
                segments: diarizationSegments,
                relabels: ["Speaker 1": "Local speaker"]
            )
        ]
        let prints = SpeakerIdentityCapture.candidateVoiceprints(
            meetingID: 1,
            transcript: "[00:00:01] Local speaker: words",
            routes: routes,
            skippingLabels: [],
            batchID: "batch",
            now: meetingStart
        )

        #expect(prints.isEmpty)
    }

    @Test("a transcript with carriage returns shows every label")
    func carriageReturnTranscriptShowsEveryLabel() {
        let transcript = "[00:00:01] Speaker 1: words\r\n[00:00:02] Speaker 2: more words"

        let labels = SpeakerIdentityCapture.transcriptLabels(in: transcript)

        #expect(labels.contains("Speaker 1"))
        #expect(labels.contains("Speaker 2"))
    }

    @Test("a re-transcription with no usable new label keeps the stored samples")
    func reTranscriptionWithoutUsableLabelKeepsSamples() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: basisVector(at: 0))
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: "[00:00:01] Multiple speakers: words",
            routePrints: SpeakerRoutePrints(
                route: .mixed,
                prints: ["3": print(embedding: basisVector(at: 3))],
                segments: diarizationSegments
            ),
            config: AppConfig(),
            store: store
        )
        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        let stored = try store.speakerVoiceprints(meetingID: meetingID)
        let confirmed = try #require(stored.first { $0.confirmed })
        #expect(confirmed.speakerLabel == "Speaker 1")
        #expect(confirmed.personID == personA)
        #expect(try store.droppedSpeakerNames(meetingID: meetingID).map(\.personID) == [personA])
    }

    @Test("a re-transcription with voice memory off removes prints even with no usable label")
    func reTranscriptionWithoutVoiceMemoryRemovesPrints() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: basisVector(at: 0))
        ])

        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: "[00:00:01] Speaker 1: words",
            // The only print belongs to a raw speaker id no segment carries, so the
            // pass finds no label to plan a name for.
            routePrints: SpeakerRoutePrints(
                route: .system,
                prints: ["9": print(embedding: basisVector(at: 3))],
                segments: diarizationSegments
            ),
            config: config,
            store: store
        )
        #expect(prepared.summaryTranscript.contains("Speaker 1"))
        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
    }

    @Test("calibration keeps a teaching sample below the teach floor out of a name")
    func teachingSampleBelowTeachFloorDoesNotTeach() throws {
        let samples = [
            calibrationSample(meeting: 1, person: "person-a", embedding: basisVector(at: 0), speechSeconds: 12),
            calibrationSample(meeting: 2, person: "person-a", embedding: basisVector(at: 0), speechSeconds: 1),
        ]

        let floored = try #require(
            SpeakerThresholdCalibration.leaveOneMeetingOut(
                samples: samples,
                steps: [0.5],
                margin: 0.05,
                minimumSuggestSeconds: 0,
                minimumTeachSeconds: 10
            ).first
        )

        // The one-second voice is too short to teach the other meeting's sample.
        #expect(floored.unnamed == 1)
        #expect(floored.right == 1)

        let unfloored = try #require(
            SpeakerThresholdCalibration.leaveOneMeetingOut(
                samples: samples,
                steps: [0.5],
                margin: 0.05,
                minimumSuggestSeconds: 0,
                minimumTeachSeconds: 0
            ).first
        )
        #expect(unfloored.unnamed == 0)
        #expect(unfloored.right == 2)
    }

    @Test("calibration gives one person to one label per meeting")
    func onePersonGetsOneLabelPerMeeting() throws {
        let samples = [
            calibrationSample(meeting: 1, person: "person-a", embedding: basisVector(at: 0), speechSeconds: 12),
            calibrationSample(meeting: 1, person: "person-a", embedding: basisVector(at: 0), speechSeconds: 12),
            calibrationSample(meeting: 2, person: "person-a", embedding: basisVector(at: 0), speechSeconds: 12),
        ]

        let row = try #require(
            SpeakerThresholdCalibration.leaveOneMeetingOut(
                samples: samples,
                steps: [0.5],
                margin: 0.05,
                minimumSuggestSeconds: 0,
                minimumTeachSeconds: 0
            ).first
        )

        // The meeting heard twice gives its person one label and leaves the other
        // sample unnamed, while the single-sample meeting is named once.
        #expect(row.unnamed == 1)
        #expect(row.wrong == 0)
        #expect(row.right == 2)
        #expect(row.total == 3)
    }
}
