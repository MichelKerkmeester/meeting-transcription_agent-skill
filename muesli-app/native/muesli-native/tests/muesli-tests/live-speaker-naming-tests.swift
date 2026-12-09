// ───────────────────────────────────────────────────────────────
// MODULE: Live Speaker Naming Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

// Matrix axes: switch (on, off), voice memory (on, off), chunk length (under, over minimum),
// voice state (candidate, named, unnamed), matcher outcome (none, suggest, auto), stop (before,
// after), live config (default, changed).
// Adversarial rows: empty people snapshot, embedding failures in a row, backlog.

@Suite("Live speaker naming")
struct LiveSpeakerNamingTests {

    // Unit vector whose cosine to axis `a` is `c`, with the rest on axis `b`.
    private func vector(
        cosine c: Float,
        axis a: Int = 0,
        rest b: Int = 1,
        dimension: Int = 8
    ) -> [Float] {
        var values = [Float](repeating: 0, count: dimension)
        values[a] = c
        values[b] = (1 - c * c).squareRoot()
        return values
    }

    private var displayNames: [String: String] {
        ["person-a": "Person A", "person-b": "Person B"]
    }

    private func sample(_ embedding: [Float]) -> SpeakerVoiceprintMatcher.PersonSamples.Sample {
        SpeakerVoiceprintMatcher.PersonSamples.Sample(
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: 20
        )
    }

    private func person(
        _ personID: String,
        embedding: [Float]
    ) -> SpeakerVoiceprintMatcher.PersonSamples {
        SpeakerVoiceprintMatcher.PersonSamples(
            personID: personID,
            samples: [sample(embedding)]
        )
    }

    private func makeNaming(
        people: [SpeakerVoiceprintMatcher.PersonSamples],
        displayNames: [String: String] = [:]
    ) -> LiveSpeakerNaming {
        LiveSpeakerNaming(
            people: people,
            displayNames: displayNames,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(),
            config: LiveSpeakerConfig()
        )
    }

    // Feeds one two-second chunk per id through the actor, in the given voice direction.
    private func nameChunks(
        _ naming: LiveSpeakerNaming,
        ids: [UUID],
        cosine: Float
    ) async -> [String?] {
        let embedding = vector(cosine: cosine)
        var outcomes: [String?] = []
        for (index, id) in ids.enumerated() {
            let start = Double(index) * 2
            let outcome = await naming.nameChunk(
                segmentIDs: [id],
                range: start...(start + 2),
                embed: { embedding }
            )
            outcomes.append(outcome)
        }
        return outcomes
    }

    // Names one two-second chunk at its own slot, so every chunk has its own range.
    private func nameOne(
        _ naming: LiveSpeakerNaming,
        at slot: Int,
        embed: LiveSpeakerNaming.Embedder
    ) async -> String? {
        let start = Double(slot) * 2
        return await naming.nameChunk(segmentIDs: [UUID()], range: start...(start + 2), embed: embed)
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-live-naming-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private static func stamp(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%02d:%02d:%02d", total / 3600, total % 3600 / 60, total % 60)
    }

    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        var value: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }

        func increment() {
            lock.lock()
            count += 1
            lock.unlock()
        }
    }

    private enum SyntheticFailure: Error {
        case embedding
    }

    // Holds the pending embeds until the test releases them, so the backlog is deterministic.
    private actor EmbedGate {
        private var started = 0
        private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
        private var isReleased = false

        func begin() async {
            started += 1
            if !isReleased {
                await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                    releaseWaiters.append(continuation)
                }
            }
        }

        // Reports a start count the deadline cut short, so a start that never comes fails the
        // test instead of suspending it.
        func waitForStarts(_ count: Int, timeoutSeconds: Double = 5) async -> Bool {
            let deadline = ContinuousClock.now.advanced(by: .seconds(timeoutSeconds))
            while started < count {
                if ContinuousClock.now >= deadline {
                    return false
                }
                try? await Task.sleep(for: .milliseconds(10))
            }
            return true
        }

        func release() {
            isReleased = true
            let waiters = releaseWaiters
            releaseWaiters = []
            for waiter in waiters {
                waiter.resume()
            }
        }
    }

    @Test("the switch needs both live names and voice memory, and gates the provider")
    func switchGatesTheProvider() {
        #expect(LiveSpeakerConfig.isEnabled(AppConfig()))

        var namesOff = AppConfig()
        namesOff.speakerLiveNamesEnabled = false
        #expect(!LiveSpeakerConfig.isEnabled(namesOff))

        var memoryOff = AppConfig()
        memoryOff.speakerVoiceMemoryEnabled = false
        #expect(!LiveSpeakerConfig.isEnabled(memoryOff))

        let namesOffCounter = Counter()
        let namesOffTask = LiveSpeakerNaming.begin(config: namesOff, people: {
            namesOffCounter.increment()
            return LiveSpeakerPeople.empty
        })
        #expect(namesOffTask == nil)

        let memoryOffCounter = Counter()
        let memoryOffTask = LiveSpeakerNaming.begin(config: memoryOff, people: {
            memoryOffCounter.increment()
            return LiveSpeakerPeople.empty
        })
        #expect(memoryOffTask == nil)

        #expect(namesOffCounter.value == 0)
        #expect(memoryOffCounter.value == 0)
    }

    @Test("begin reads the provider snapshot once and names from it")
    func beginNamesFromProviderSnapshot() async throws {
        let counter = Counter()
        let snapshot = LiveSpeakerPeople(
            samples: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let task = try #require(LiveSpeakerNaming.begin(config: AppConfig(), people: {
            counter.increment()
            return snapshot
        }))

        let naming = await task.value
        #expect(counter.value == 1)

        let outcomes = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.95)
        #expect(outcomes[0] == nil)
        #expect(outcomes[1] == nil)
        #expect(outcomes[2] == "Person A")
    }

    @Test("a changed grouping setting reaches the live naming and names a voice sooner")
    func changedConfigReachesLiveNaming() async throws {
        var eager = AppConfig()
        eager.speakerLiveCandidateSegments = 1

        let snapshot = LiveSpeakerPeople(
            samples: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let eagerTask = try #require(LiveSpeakerNaming.begin(config: eager, people: { snapshot }))
        let defaultTask = try #require(LiveSpeakerNaming.begin(config: AppConfig(), people: { snapshot }))
        let eagerNaming = await eagerTask.value
        let defaultNaming = await defaultTask.value

        let embedding = vector(cosine: 0.95)
        // The chunk is long enough for the matcher to suggest and too short to confirm a voice by time.
        let eagerOutcome = await eagerNaming.nameChunk(segmentIDs: [UUID()], range: 0...4, embed: { embedding })
        let defaultOutcome = await defaultNaming.nameChunk(segmentIDs: [UUID()], range: 0...4, embed: { embedding })

        // One chunk is enough for the changed setting, while the default keeps it a candidate.
        #expect(eagerOutcome == "Person A")
        #expect(defaultOutcome == nil)
    }

    @Test("a candidate voice stays hidden and is named once it is confirmed")
    func candidateHoldThenNamed() async throws {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let ids = [UUID(), UUID(), UUID()]

        let outcomes = await nameChunks(naming, ids: ids, cosine: 0.95)

        #expect(outcomes[0] == nil)
        #expect(outcomes[1] == nil)
        #expect(outcomes[2] == "Person A")
        let stored = await naming.name(for: ids[2])
        #expect(stored == "Person A")
    }

    @Test("a score between the floors suggests the person and the suggestion is shown")
    func suggestOutcomeIsNamed() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )

        let outcomes = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.55)

        #expect(outcomes[0] == nil)
        #expect(outcomes[1] == nil)
        #expect(outcomes[2] == "Person A")
    }

    @Test("a confirmed voice the matcher rejects stays unnamed")
    func matcherNoneStaysUnnamed() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )

        let outcomes = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.2)

        #expect(outcomes.allSatisfy { $0 == nil })
        let namedCount = await naming.namedSegmentCount
        #expect(namedCount == 0)
    }

    @Test("an empty people snapshot names nobody")
    func emptyPeopleSnapshot() async {
        let naming = makeNaming(people: [], displayNames: displayNames)

        let outcomes = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.95)

        #expect(outcomes.allSatisfy { $0 == nil })
        let namedCount = await naming.namedSegmentCount
        #expect(namedCount == 0)
    }

    @Test("a chunk under the minimum length returns nil without embedding")
    func shortChunkSkipsEmbedding() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let counter = Counter()
        let embedding = vector(cosine: 0.95)

        let outcome = await naming.nameChunk(segmentIDs: [UUID()], range: 0...1, embed: {
            counter.increment()
            return embedding
        })

        #expect(outcome == nil)
        #expect(counter.value == 0)
    }

    @Test("one failed embedding skips only its chunk and the next chunk is named")
    func oneFailureSkipsOnlyItsChunk() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let embedding = vector(cosine: 0.95)

        let warmUp = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.95)
        #expect(warmUp[2] == "Person A")

        let failed = await nameOne(naming, at: 3, embed: { throw SyntheticFailure.embedding })
        #expect(failed == nil)

        let counter = Counter()
        let next = await nameOne(naming, at: 4, embed: {
            counter.increment()
            return embedding
        })
        #expect(counter.value == 1)
        #expect(next == "Person A")
    }

    @Test("three failed embeddings in a row turn live names off for the meeting")
    func threeFailuresStopNaming() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let embedding = vector(cosine: 0.95)
        let failures = Counter()
        let fail: LiveSpeakerNaming.Embedder = {
            failures.increment()
            throw SyntheticFailure.embedding
        }

        for slot in 0..<3 {
            let outcome = await nameOne(naming, at: slot, embed: fail)
            #expect(outcome == nil)
        }
        #expect(failures.value == 3)

        let after = Counter()
        let outcome = await nameOne(naming, at: 3, embed: {
            after.increment()
            return embedding
        })
        #expect(outcome == nil)
        #expect(after.value == 0)
    }

    @Test("a success between failures starts the count again")
    func successResetsTheFailureCount() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let embedding = vector(cosine: 0.95)

        let warmUp = await nameChunks(naming, ids: [UUID(), UUID(), UUID()], cosine: 0.95)
        #expect(warmUp[2] == "Person A")

        let failures = Counter()
        let fail: LiveSpeakerNaming.Embedder = {
            failures.increment()
            throw SyntheticFailure.embedding
        }
        let good: LiveSpeakerNaming.Embedder = { embedding }

        let atThree = await nameOne(naming, at: 3, embed: fail)
        let atFour = await nameOne(naming, at: 4, embed: fail)
        let atFive = await nameOne(naming, at: 5, embed: good)
        let atSix = await nameOne(naming, at: 6, embed: fail)
        let atSeven = await nameOne(naming, at: 7, embed: fail)
        let atEight = await nameOne(naming, at: 8, embed: good)

        #expect(atThree == nil)
        #expect(atFour == nil)
        #expect(atFive == "Person A")
        #expect(atSix == nil)
        #expect(atSeven == nil)
        #expect(atEight == "Person A")
        #expect(failures.value == 4)
    }

    @Test("the failure gate closes on the third failure in a row and a success resets it")
    func failureGateCounts() {
        var gate = LiveEmbeddingFailureGate()
        #expect(gate.recordFailure() == false)
        #expect(gate.recordFailure() == false)
        gate.recordSuccess()
        #expect(gate.failuresInARow == 0)

        #expect(gate.recordFailure() == false)
        #expect(gate.recordFailure() == false)
        #expect(gate.recordFailure() == true)
        #expect(gate.isClosed)

        #expect(gate.recordFailure() == false)
        gate.recordSuccess()
        #expect(gate.isClosed)
    }

    @Test("a chunk beyond the embedding backlog returns nil without embedding")
    func backlogDropsTheExtraChunk() async {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let counter = Counter()
        let gate = EmbedGate()
        let embedding = vector(cosine: 0.95)

        let pending = LiveSpeakerNaming.maximumPendingEmbeddings
        // One task per allowed pending embed, so the backlog fills whatever the bound is.
        let tasks = (0..<pending).map { index in
            Task {
                let start = Double(index) * 2
                return await naming.nameChunk(segmentIDs: [UUID()], range: start...(start + 2), embed: {
                    counter.increment()
                    await gate.begin()
                    return embedding
                })
            }
        }

        // A busy host can hold these starts for seconds, so the wait takes the longer deadline.
        let started = await gate.waitForStarts(pending, timeoutSeconds: 30)
        #expect(started)
        #expect(counter.value == pending)

        let extraStart = Double(pending) * 2
        let extra = await naming.nameChunk(segmentIDs: [UUID()], range: extraStart...(extraStart + 2), embed: {
            counter.increment()
            return embedding
        })
        #expect(extra == nil)
        #expect(counter.value == pending)

        await gate.release()
        for task in tasks {
            _ = await task.value
        }

        // A finished embed frees its slot, so the backlog does not swallow later chunks.
        let afterRelease = Counter()
        _ = await nameOne(naming, at: pending + 4, embed: {
            afterRelease.increment()
            return embedding
        })
        #expect(afterRelease.value == 1)
    }

    @Test("finish drops the meeting names and stops further embedding")
    func finishClearsNamesAndStops() async throws {
        let naming = makeNaming(
            people: [person("person-a", embedding: vector(cosine: 1))],
            displayNames: displayNames
        )
        let ids = [UUID(), UUID(), UUID()]
        let outcomes = await nameChunks(naming, ids: ids, cosine: 0.95)
        #expect(outcomes[2] == "Person A")
        let namedBefore = await naming.namedSegmentCount
        #expect(namedBefore > 0)

        await naming.finish(segments: [])

        let namedAfter = await naming.namedSegmentCount
        #expect(namedAfter == 0)
        let stored = await naming.name(for: ids[2])
        #expect(stored == nil)

        let counter = Counter()
        let embedding = vector(cosine: 0.95)
        let afterFinish = await naming.nameChunk(segmentIDs: [UUID()], range: 6...8, embed: {
            counter.increment()
            return embedding
        })
        #expect(afterFinish == nil)
        #expect(counter.value == 0)
    }

    @Test("purity counts the chunk a speaker spans twice")
    func purityCountsMixedChunks() async {
        let naming = makeNaming(people: [])
        let embedding = vector(cosine: 1)

        _ = await naming.nameChunk(segmentIDs: [UUID()], range: 0...4, embed: { embedding })
        _ = await naming.nameChunk(segmentIDs: [UUID()], range: 4...8, embed: { embedding })

        let purity = await naming.chunkPurity(segments: [
            (speakerID: "speaker-a", start: 0, end: 6),
            (speakerID: "speaker-b", start: 6, end: 8),
        ])

        #expect(purity.total == 2)
        #expect(purity.mixed == 1)
    }

    @Test("routing transcribes under the remote label before it reports the name")
    func routingTranscribesBeforeNaming() async throws {
        let store = try makeStore()
        let meetingID = try store.createLiveMeeting(
            title: "Synthetic",
            calendarEventID: nil,
            startTime: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let segments = [
            SpeechSegment(start: 0, end: 2, text: "First line"),
            SpeechSegment(start: 2, end: 4, text: "Second line"),
        ]
        let nameTask = Task<String?, Never> { "Person A" }
        var order: [String] = []
        var transcribedSpeaker: String?
        var provisionalName: String?

        await LiveSpeakerChunkRouting.deliver(
            segments: segments,
            name: nameTask,
            onTranscribed: { delivered, speaker in
                order.append("transcribed")
                transcribedSpeaker = speaker
                let entries = delivered.map { segment in
                    LiveTranscriptCheckpointEntry(
                        timestampLabel: Self.stamp(segment.start),
                        speaker: speaker,
                        startSeconds: segment.start,
                        endSeconds: segment.end,
                        text: segment.text
                    )
                }
                _ = try? store.appendLiveTranscriptCheckpoints(
                    meetingID: meetingID,
                    entries: entries
                )
            },
            onProvisional: { _, name in
                order.append("provisional")
                provisionalName = name
            }
        )

        #expect(order == ["transcribed", "provisional"])
        #expect(transcribedSpeaker == "Others")
        #expect(provisionalName == "Person A")

        let recovered = try store.recoverLiveMeetingFromTranscriptCheckpoints(id: meetingID)
        #expect(recovered)
        let transcript = try #require(try store.meeting(id: meetingID)?.rawTranscript)
        #expect(transcript.contains("Others"))
        #expect(!transcript.contains("Person A"))
    }

    @Test("routing without a name task transcribes once and reports no name")
    func routingWithoutNameTask() async {
        var transcribed = 0
        var provisional = 0

        await LiveSpeakerChunkRouting.deliver(
            segments: [SpeechSegment(start: 0, end: 2, text: "First line")],
            name: nil,
            onTranscribed: { _, _ in transcribed += 1 },
            onProvisional: { _, _ in provisional += 1 }
        )

        #expect(transcribed == 1)
        #expect(provisional == 0)
    }
}
