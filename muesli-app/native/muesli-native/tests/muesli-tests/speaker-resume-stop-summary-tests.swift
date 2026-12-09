// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Resume Stop Summary Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// Answers the summary request of a resumed meeting and keeps the body it sent.
///
/// Only the summary host is intercepted, so a request counts as a summary
/// request and nothing else.
private final class SpeakerResumeSummaryURLProtocol: URLProtocol {
    /// Bodies arrive on a URL loading thread, so a lock guards the record.
    final class Recorded: @unchecked Sendable {
        private let lock = NSLock()
        private var bodies: [Data] = []

        func append(_ body: Data) {
            lock.lock()
            bodies.append(body)
            lock.unlock()
        }

        var count: Int {
            lock.lock()
            defer { lock.unlock() }
            return bodies.count
        }

        var first: Data? {
            lock.lock()
            defer { lock.unlock() }
            return bodies.first
        }

        func reset() {
            lock.lock()
            bodies.removeAll()
            lock.unlock()
        }
    }

    static let recorded = Recorded()

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "resume-summary.example.test"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    /// URLSession can hand the body over as a stream instead of data.
    static func bodyData(for request: URLRequest) -> Data {
        if let body = request.httpBody {
            return body
        }
        guard let stream = request.httpBodyStream else {
            return Data()
        }
        stream.open()
        defer { stream.close() }
        let bufferSize = 1_024
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        var body = Data()
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            guard read > 0 else { break }
            body.append(contentsOf: buffer.prefix(read))
        }
        return body
    }

    override func startLoading() {
        Self.recorded.append(Self.bodyData(for: request))
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let payload = Data(#"{"choices":[{"message":{"content":"Synthetic notes"}}]}"#.utf8)
        let response = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: payload)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite("Speaker resume stop summary", .serialized)
@MainActor
struct SpeakerResumeStopSummaryTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private struct Environment {
        let directory: URL
        let store: DictationStore
        let config: AppConfig
        let controller: MuesliController
    }

    @Test("a resumed stop leaves the summary to the join")
    func resumedStopLeavesSummaryToJoin() async throws {
        try await withEnvironment { environment in
            let meetingID = try seedMeeting(in: environment.store)
            environment.controller.pendingResumePriorTranscript[meetingID] = Self.priorTranscript
            let producer = ContractProducer(useQueue: false, wrapped: false)
            let session = await makeSession(producer: producer, config: environment.config,
                                            directory: environment.directory)
            environment.controller.attachStopSummaryHooks(to: session, meetingID: meetingID)

            try await session.testingStartCapture()
            try producer.emit([1, 2, 3], at: 100)
            let result = try await session.stop()
            removeRecordings(of: result)

            #expect(SpeakerResumeSummaryURLProtocol.recorded.count == 0)
            #expect(result.formattedNotes.isEmpty)
        }
    }

    @Test("an ordinary stop writes one summary")
    func ordinaryStopWritesOneSummary() async throws {
        try await withEnvironment { environment in
            let meetingID = try seedMeeting(in: environment.store)
            let producer = ContractProducer(useQueue: false, wrapped: false)
            let session = await makeSession(producer: producer, config: environment.config,
                                            directory: environment.directory)
            environment.controller.attachStopSummaryHooks(to: session, meetingID: meetingID)

            try await session.testingStartCapture()
            try producer.emit([1, 2, 3], at: 100)
            let result = try await session.stop()
            removeRecordings(of: result)

            #expect(SpeakerResumeSummaryURLProtocol.recorded.count == 1)
            // Failure notes also carry the written notes, so only the summary text proves the request landed.
            #expect(result.formattedNotes == "Synthetic notes")
        }
    }

    @Test("the resumed summary is requested once, with the set-apart names")
    func resumedSummaryNamesAreSetApart() async throws {
        try await withEnvironment(configure: { config in
            config.speakerVoiceMemoryEnabled = true
            config.speakerAutoNamingEnabled = true
        }) { environment in
            let prior = Self.priorTranscript
            let meetingID = try seedMeeting(in: environment.store, transcript: prior)
            let personA = try makePerson(in: environment.store, meetingID: meetingID,
                                         identifier: "contact:person-a", name: "Person A")
            // Each voice is its own axis, so the two prints cannot resemble each other.
            try environment.store.insertSpeakerVoiceprints([
                SpeakerVoiceprint(
                    meetingID: meetingID,
                    route: .system,
                    speakerLabel: "Speaker 1",
                    speakerKey: "system:7",
                    embedding: basisVector(at: 0),
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 12
                )
            ])
            try environment.store.confirmSpeaker(meetingID: meetingID, route: .system,
                                                 label: "Speaker 1", personID: personA)
            _ = try teach(person: "Person B", identifier: "contact:person-b",
                          embedding: basisVector(at: 5), in: environment.store)

            let stopped = MeetingSessionResult(
                title: "Synthetic title",
                originalTitle: "Synthetic meeting",
                calendarEventID: nil,
                startTime: meetingStart.addingTimeInterval(30),
                endTime: meetingStart.addingTimeInterval(60),
                durationSeconds: 30,
                rawTranscript: "[00:00:02] Speaker 1: later words",
                formattedNotes: "",
                retainedRecordingURL: nil,
                retainedRecordingError: nil,
                systemRecordingURL: nil,
                templateSnapshot: MeetingTemplates.auto.snapshot,
                speakerRoutePrints: [
                    SpeakerRoutePrints(
                        route: .system,
                        prints: [
                            "7": SpeakerPrint(embedding: basisVector(at: 5), speechSeconds: 12,
                                              longestStart: 2, longestEnd: 4)
                        ],
                        segments: [
                            TimedSpeakerSegment(speakerId: "7", embedding: [], startTimeSeconds: 2,
                                                endTimeSeconds: 4, qualityScore: 1)
                        ]
                    )
                ]
            )
            environment.controller.pendingResumePriorTranscript[meetingID] = prior

            let merged = await environment.controller.mergedResumeResult(for: stopped, meetingID: meetingID)

            #expect(SpeakerResumeSummaryURLProtocol.recorded.count == 1)
            let body = try #require(SpeakerResumeSummaryURLProtocol.recorded.first)
            let text = String(decoding: body, as: UTF8.self)
            #expect(text.contains("Person A: earlier words"))
            #expect(text.contains("Person B: later words"))
            #expect(!text.contains("Person A: later words"))
            #expect(merged.formattedNotes == "Synthetic notes")
        }
    }

    private static let priorTranscript = "[00:00:01] Speaker 1: earlier words"

    /// Runs a test against the summary stub and removes the temporary support directory.
    private func withEnvironment(
        configure: (inout AppConfig) -> Void = { _ in },
        _ exercise: @MainActor (Environment) async throws -> Void
    ) async throws {
        SpeakerResumeSummaryURLProtocol.recorded.reset()
        URLProtocol.registerClass(SpeakerResumeSummaryURLProtocol.self)
        defer { URLProtocol.unregisterClass(SpeakerResumeSummaryURLProtocol.self) }
        let environment = try makeEnvironment(configure: configure)
        defer { try? FileManager.default.removeItem(at: environment.directory) }
        try await exercise(environment)
    }

    private func makeEnvironment(configure: (inout AppConfig) -> Void) throws -> Environment {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-resume-stop-summary-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: directory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        var config = AppConfig()
        config.meetingSummaryBackend = MeetingSummaryBackendOption.customLLM.backend
        config.customLLMURL = "https://resume-summary.example.test/v1"
        config.customLLMModel = "synthetic-model"
        config.customLLMFormat = CustomLLMFormat.openAI.rawValue
        config.meetingSummaryRetryCount = 0
        config.enableLiveStreamingPartials = false
        config.enableScreenContext = false
        config.soundEnabled = false
        configure(&config)
        let configStore = makeTestConfigStore(supportDirectory: directory)
        // The controller reads the saved config at init.
        configStore.save(config)
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
        return Environment(directory: directory, store: store, config: config, controller: controller)
    }

    private func makeSession(
        producer: ContractProducer,
        config: AppConfig,
        directory: URL
    ) async -> MeetingSession {
        let coordinator = TranscriptionCoordinator()
        await coordinator.testingInstallASR(prepare: { _ in }, infer: { _, _ in .init(text: "", segments: []) })
        let route = RouteAwareMeetingMicRecorder(systemDefaultRecorder:
            StreamingMeetingMicRecorderAdapter(recorder: producer, kind: .systemDefaultStreaming))
        let session = MeetingSession(
            title: "Synthetic meeting",
            calendarEventID: nil,
            backend: .parakeetEnglish,
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            config: config,
            templateSnapshot: .init(id: "test", name: "test", kind: .custom, prompt: ""),
            transcriptionCoordinator: coordinator,
            meetingMicRecorder: route,
            systemAudioCapture: ContractSystemAudio(),
            aec: MeetingNeuralAec(preloadedProcessor: ContractAecProcessor())
        )
        // The live title answers the title step, so a summary is the only request left.
        session.liveTitleProvider = { "Synthetic title" }
        session.manualNotesProvider = { "synthetic notes" }
        return session
    }

    private func seedMeeting(in store: DictationStore, transcript: String = "") throws -> Int64 {
        try store.insertMeeting(
            title: "Synthetic meeting",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: transcript,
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

    /// A person learns a voice only from a confirmed print, so teaching uses its own meeting.
    private func teach(
        person: String,
        identifier: String,
        embedding: [Float],
        in store: DictationStore
    ) throws -> String {
        let meetingID = try seedMeeting(in: store)
        let personID = try makePerson(in: store, meetingID: meetingID, identifier: identifier, name: person)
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
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        return personID
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private func removeRecordings(of result: MeetingSessionResult) {
        for url in [result.retainedRecordingURL, result.systemRecordingURL].compactMap({ $0 }) {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
