// ───────────────────────────────────────────────────────────────
// MODULE: Streaming Vad Controller Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
@testable import MuesliNativeApp

private actor StreamingVadTestProbe {
    private(set) var processedCount = 0
    private(set) var inFlightCount = 0
    private(set) var maxConcurrentCount = 0
    private(set) var boundaryCount = 0

    func processingStarted() {
        inFlightCount += 1
        maxConcurrentCount = max(maxConcurrentCount, inFlightCount)
    }

    func processingFinished() {
        inFlightCount = max(0, inFlightCount - 1)
        processedCount += 1
    }

    func boundaryTriggered() {
        boundaryCount += 1
    }
}

private final class StreamingVadBoundaryProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var countStorage = 0

    var count: Int {
        lock.withLock { countStorage }
    }

    func boundaryTriggered() {
        lock.withLock {
            countStorage += 1
        }
    }
}

private final class StreamingVadEventScript: @unchecked Sendable {
    private let lock = NSLock()
    private var queue: [VadStreamEvent.Kind] = []

    var remaining: Int {
        lock.withLock { queue.count }
    }

    func push(_ kind: VadStreamEvent.Kind) {
        lock.withLock { queue.append(kind) }
    }

    func next() -> VadStreamEvent? {
        lock.withLock {
            guard !queue.isEmpty else { return nil }
            return VadStreamEvent(kind: queue.removeFirst(), sampleIndex: VadManager.chunkSize)
        }
    }
}

@Suite("StreamingVadController", .serialized)
struct StreamingVadControllerTests {
    @Test("serializes streaming VAD processing to a single in-flight chunk")
    func serializesChunkProcessing() async throws {
        let probe = StreamingVadTestProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 3600,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                await probe.processingStarted()
                try? await Task.sleep(for: .milliseconds(25))
                await probe.processingFinished()
                return VadStreamResult(state: state, event: nil, probability: 0.0)
            }
        )

        controller.start()
        for _ in 0..<10 {
            controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))
        }

        let deadline = ContinuousClock.now + .seconds(20)
        while await probe.processedCount < 10, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(await probe.processedCount == 10)
        #expect(await probe.maxConcurrentCount == 1)
    }

    @Test("buffers chunks that arrive before stream state initialization completes")
    func buffersChunksBeforeStateReady() async throws {
        let probe = StreamingVadTestProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 3600,
            makeInitialState: {
                try? await Task.sleep(for: .milliseconds(120))
                return VadStreamState.initial()
            },
            processStreamChunk: { _, state in
                await probe.processingStarted()
                try? await Task.sleep(for: .milliseconds(10))
                await probe.processingFinished()
                return VadStreamResult(state: state, event: nil, probability: 0.0)
            }
        )

        controller.start()
        for _ in 0..<3 {
            controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))
        }

        let deadline = ContinuousClock.now + .seconds(2)
        while await probe.processedCount < 3, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(await probe.processedCount == 3)
        #expect(await probe.maxConcurrentCount == 1)
    }

    @Test("emits a chunk boundary when streaming VAD detects speech end")
    func emitsChunkBoundaryOnSpeechEnd() async throws {
        let probe = StreamingVadTestProbe()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 3600,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                await probe.processingStarted()
                await probe.processingFinished()
                return VadStreamResult(
                    state: state,
                    event: VadStreamEvent(kind: .speechEnd, sampleIndex: VadManager.chunkSize),
                    probability: 0.05
                )
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        controller.start()
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let deadline = ContinuousClock.now + .seconds(3)
        while boundaryProbe.count < 1, ContinuousClock.now < deadline {
            // The controller deliberately delivers boundaries on the main queue.
            // Yield there so this non-main-actor test exercises that delivery.
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(boundaryProbe.count == 1)
    }

    @Test("ignores stale VAD results after stop and restart")
    func ignoresStaleResultsAfterRestart() async throws {
        let probe = StreamingVadTestProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 3600,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                await probe.processingStarted()
                try? await Task.sleep(for: .milliseconds(120))
                await probe.processingFinished()
                return VadStreamResult(
                    state: state,
                    event: VadStreamEvent(kind: .speechEnd, sampleIndex: VadManager.chunkSize),
                    probability: 0.05
                )
            }
        )

        controller.onChunkBoundary = {
            Task { await probe.boundaryTriggered() }
        }

        controller.start()
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let startedDeadline = ContinuousClock.now + .seconds(1)
        while await probe.inFlightCount == 0, ContinuousClock.now < startedDeadline {
            try? await Task.sleep(for: .milliseconds(10))
        }

        controller.stop()
        controller.start()

        let finishedDeadline = ContinuousClock.now + .seconds(2)
        while await probe.processedCount < 1, ContinuousClock.now < finishedDeadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(await probe.processedCount == 1)
        #expect(await probe.boundaryCount == 0)
    }

    @Test("stale drainer does not clear restarted session queue")
    func staleDrainerDoesNotClearRestartedSessionQueue() async throws {
        let probe = StreamingVadTestProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 3600,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                await probe.processingStarted()
                try? await Task.sleep(for: .milliseconds(120))
                await probe.processingFinished()
                return VadStreamResult(state: state, event: nil, probability: 0.0)
            }
        )

        controller.start()
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let startedDeadline = ContinuousClock.now + .seconds(1)
        while await probe.inFlightCount == 0, ContinuousClock.now < startedDeadline {
            try? await Task.sleep(for: .milliseconds(10))
        }

        controller.stop()
        controller.start()
        for _ in 0..<3 {
            controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))
        }

        let finishedDeadline = ContinuousClock.now + .seconds(2)
        while await probe.processedCount < 4, ContinuousClock.now < finishedDeadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(await probe.processedCount == 4)
    }

    @Test("a forced rotation during speech waits for the end of speech")
    func forcedRotationWaitsForSpeechEnd() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 1.0,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        controller.start()
        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let speechDeadline = ContinuousClock.now + .milliseconds(2500)
        while ContinuousClock.now < speechDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        // Speech is still active, so the forced cut at the maximum must wait.
        #expect(boundaryProbe.count == 0)

        script.push(.speechEnd)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let boundaryDeadline = ContinuousClock.now + .seconds(10)
        while boundaryProbe.count < 1, ContinuousClock.now < boundaryDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(boundaryProbe.count >= 1)
    }

    @Test("a pending rotation is forced at the hard limit when speech never ends")
    func pendingRotationIsForcedAtHardLimit() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 1.0,
            hardLimitExtension: 2.0,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        let startedAt = ContinuousClock.now
        controller.start()
        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let holdDeadline = startedAt + .milliseconds(2000)
        while ContinuousClock.now < holdDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        // Speech never ends, so the pending cut is still held short of the hard limit.
        #expect(boundaryProbe.count == 0)

        let hardLimitDeadline = startedAt + .seconds(15)
        while boundaryProbe.count < 1, ContinuousClock.now < hardLimitDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        #expect(boundaryProbe.count >= 1)
    }

    @Test("a forced rotation during silence is immediate")
    func forcedRotationDuringSilenceIsImmediate() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 1.0,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        let startedAt = ContinuousClock.now
        controller.start()

        let silenceDeadline = startedAt + .seconds(15)
        while boundaryProbe.count < 1, ContinuousClock.now < silenceDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        // Nothing is speaking, so the forced cut was free to fire without waiting.
        #expect(boundaryProbe.count >= 1)
    }

    @Test("a pending rotation does not survive stop and start")
    func pendingRotationDoesNotSurviveRestart() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0.5,
            maxChunkDuration: 1.0,
            hardLimitExtension: 5,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        controller.start()
        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let pendingDeadline = ContinuousClock.now + .milliseconds(1500)
        while ContinuousClock.now < pendingDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        controller.stop()
        controller.start()
        script.push(.speechEnd)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let drainedDeadline = ContinuousClock.now + .seconds(1)
        while script.remaining > 0, ContinuousClock.now < drainedDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        let settleDeadline = ContinuousClock.now + .milliseconds(100)
        while ContinuousClock.now < settleDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        // The restarted session is younger than the minimum duration, so a pending flag that survived would cut here.
        #expect(boundaryProbe.count == 0)
    }

    @Test("a speech end clears the speech state so the next cut in silence is immediate")
    func speechEndClearsSpeechState() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 1.0,
            hardLimitExtension: 5,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        controller.start()
        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let pendingDeadline = ContinuousClock.now + .milliseconds(1500)
        while ContinuousClock.now < pendingDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        script.push(.speechEnd)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let speechEndDeadline = ContinuousClock.now + .seconds(10)
        while boundaryProbe.count < 1, ContinuousClock.now < speechEndDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        let silenceDeadline = ContinuousClock.now + .seconds(15)
        while boundaryProbe.count < 2, ContinuousClock.now < silenceDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        // With no speech the timer must cut again at once, a speech state that stayed set would defer for the whole hard limit.
        #expect(boundaryProbe.count >= 2)
    }

    @Test("a speech end consumes the pending cut so a later speech is not cut at once")
    func speechEndConsumesPendingCut() async throws {
        let script = StreamingVadEventScript()
        let boundaryProbe = StreamingVadBoundaryProbe()
        let controller = StreamingVadController(
            minChunkDuration: 0,
            maxChunkDuration: 1.0,
            hardLimitExtension: 5,
            makeInitialState: { VadStreamState.initial() },
            processStreamChunk: { _, state in
                VadStreamResult(state: state, event: script.next(), probability: 0.5)
            }
        )

        controller.onChunkBoundary = {
            boundaryProbe.boundaryTriggered()
        }

        controller.start()
        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let pendingDeadline = ContinuousClock.now + .milliseconds(1500)
        while ContinuousClock.now < pendingDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        script.push(.speechEnd)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let speechEndDeadline = ContinuousClock.now + .seconds(10)
        while boundaryProbe.count < 1, ContinuousClock.now < speechEndDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }

        script.push(.speechStart)
        controller.processAudio([Float](repeating: 0, count: VadManager.chunkSize))

        let newSpeechDeadline = ContinuousClock.now + .milliseconds(1750)
        while ContinuousClock.now < newSpeechDeadline {
            await MainActor.run {}
            try? await Task.sleep(for: .milliseconds(20))
        }
        controller.stop()

        // The pending flag was spent by the speech end, so the timer defers again instead of cutting inside the new speech.
        #expect(boundaryProbe.count == 1)
    }
}
