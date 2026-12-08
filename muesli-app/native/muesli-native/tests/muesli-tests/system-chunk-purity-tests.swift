// ───────────────────────────────────────────────────────────────
// MODULE: System Chunk Purity Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

// Matrix axes: chunks (none, one, several), speakers per chunk (none, one, two, one repeated),
// overlap against the minimum (under, equal, over, zero), minimum (typical, zero, negative,
// non-finite), segment span (usable, zero length, reversed, non-finite). 11 tests.

@Suite("System chunk purity")
struct SystemChunkPurityTests {

    @Test("no chunks gives zero totals")
    func emptyChunks() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [],
            segments: [],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 0)
        #expect(result.mixed == 0)
    }

    @Test("chunks without segments are counted but never mixed")
    func noSegments() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...4.0, 4.0...8.0, 8.0...12.0],
            segments: [],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 3)
        #expect(result.mixed == 0)
    }

    @Test("one speaker spread across every chunk leaves none mixed")
    func singleSpeaker() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...4.0, 4.0...8.0, 8.0...12.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 12.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 3)
        #expect(result.mixed == 0)
    }

    @Test("two speakers on one chunk mix it")
    func twoSpeakers() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 3.0),
                (speakerID: "speaker-b", start: 3.0, end: 5.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 1)
        #expect(result.mixed == 1)
    }

    @Test("a short second voice only mixes once it clears its own minimum")
    func shortOverlap() {
        let short = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 3.0),
                (speakerID: "speaker-b", start: 4.6, end: 9.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(short.mixed == 0)

        let lowered = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 3.0),
                (speakerID: "speaker-b", start: 4.6, end: 9.0),
            ],
            minimumOverlapSeconds: 0.3
        )
        #expect(lowered.mixed == 1)

        let exactlyAtMinimum = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 3.0),
                (speakerID: "speaker-b", start: 4.5, end: 9.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(exactlyAtMinimum.mixed == 0)
    }

    @Test("short visits from one speaker add up as a single voice")
    func sameSpeakerSegments() {
        // Overlap adds up per speaker, so brief visits can together clear the minimum.
        let shared = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 0.4),
                (speakerID: "speaker-a", start: 1.0, end: 1.4),
                (speakerID: "speaker-b", start: 2.0, end: 3.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(shared.mixed == 1)

        let alone = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 0.4),
                (speakerID: "speaker-a", start: 1.0, end: 1.4),
                (speakerID: "speaker-b", start: 4.8, end: 5.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(alone.mixed == 0)
    }

    @Test("a speaker change inside one chunk mixes only that chunk")
    func speakerChangeAcrossChunks() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...4.0, 4.0...8.0, 8.0...12.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 6.0),
                (speakerID: "speaker-b", start: 6.0, end: 12.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 3)
        #expect(result.mixed == 1)
    }

    @Test("segments without a usable span are ignored")
    func invalidSegments() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 4.0),
                (speakerID: "speaker-b", start: 2.0, end: 2.0),
                (speakerID: "speaker-b", start: 3.0, end: 1.0),
                (speakerID: "speaker-b", start: Double.nan, end: 5.0),
                (speakerID: "speaker-b", start: 1.0, end: Double.infinity),
                (speakerID: "speaker-b", start: -Double.infinity, end: 5.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(result.total == 1)
        #expect(result.mixed == 0)
    }

    @Test("a negative or non-finite minimum behaves like zero")
    func negativeMinimum() {
        for minimum in [-1.0, Double.nan, -Double.infinity] {
            let result = SystemChunkPurity.mixedChunkCount(
                chunks: [0.0...5.0],
                segments: [
                    (speakerID: "speaker-a", start: 0.0, end: 1.0),
                    (speakerID: "speaker-b", start: 4.9, end: 5.0),
                ],
                minimumOverlapSeconds: minimum
            )
            #expect(result.mixed == 1)
        }
    }

    @Test("an overlap of zero never mixes a chunk")
    func zeroOverlap() {
        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...5.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 5.0),
                (speakerID: "speaker-b", start: 6.0, end: 9.0),
            ],
            minimumOverlapSeconds: 0
        )
        #expect(result.mixed == 0)
    }

    @Test("summary holds only the two counts")
    func summaryText() {
        #expect(SystemChunkPurity.summary(total: 12, mixed: 3) == "chunks=12 mixed=3")
        #expect(SystemChunkPurity.summary(total: 0, mixed: 0) == "chunks=0 mixed=0")

        let result = SystemChunkPurity.mixedChunkCount(
            chunks: [0.0...4.0, 4.0...8.0],
            segments: [
                (speakerID: "speaker-a", start: 0.0, end: 6.0),
                (speakerID: "speaker-b", start: 3.0, end: 4.0),
            ],
            minimumOverlapSeconds: 0.5
        )
        #expect(SystemChunkPurity.summary(total: result.total, mixed: result.mixed) == "chunks=2 mixed=1")
    }
}
