// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Retranscription Routes Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
import SQLite3
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-retranscription-routes-\(UUID().uuidString).db")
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

private func basisVector(at index: Int) -> [Float] {
    var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
    values[index] = 1
    return values
}

private func print(embedding: [Float]) -> SpeakerPrint {
    SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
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

private func systemRoute(prints: [String: SpeakerPrint]) -> SpeakerRoutePrints {
    SpeakerRoutePrints(route: .system, prints: prints, segments: diarizationSegments)
}

private func microphoneRoute(prints: [String: SpeakerPrint]) -> SpeakerRoutePrints {
    SpeakerRoutePrints(route: .microphone, prints: prints, segments: localMicDiarizationSegments)
}

@Suite("Speaker retranscription routes")
struct SpeakerRetranscriptionRoutesTests {
    @Test("no routes keeps the rows")
    func noRoutesKeepsRows() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: [],
            config: AppConfig(),
            store: store
        )

        #expect(prepared.step == .keepRows)
        #expect(prepared.summaryTranscript == systemTranscript)
    }

    @Test("empty prints keep the rows")
    func emptyPrintsKeepRows() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: [
                systemRoute(prints: [:]),
                microphoneRoute(prints: [:]),
            ],
            config: AppConfig(),
            store: store
        )

        #expect(prepared.step == .keepRows)
        #expect(prepared.summaryTranscript == systemTranscript)
    }

    @Test("microphone prints alone are planned")
    func microphonePrintsAloneArePlanned() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let transcript = "[10:00:01] Local speaker 1: Synthetic one"
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = true

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: transcript,
            routes: [
                microphoneRoute(
                    prints: ["local-7": print(embedding: basisVector(at: 0))]
                )
            ],
            config: config,
            store: store
        )

        #expect(prepared.step != .keepRows)
    }

    @Test("one route matches the routes array")
    func singleRouteMatchesRoutesArray() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let route = systemRoute(prints: ["7": print(embedding: basisVector(at: 0))])
        let now = meetingStart.addingTimeInterval(60)
        // A plan that writes rows carries a fresh batch id, so voice memory is off
        // and the two calls differ only in how the route is passed.
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false

        let single = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: route,
            config: config,
            store: store,
            now: now
        )
        let routes = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: [route],
            config: config,
            store: store,
            now: now
        )

        #expect(single == routes)
    }
}
