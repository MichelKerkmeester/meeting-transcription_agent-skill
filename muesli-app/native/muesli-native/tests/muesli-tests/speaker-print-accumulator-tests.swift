// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Print Accumulator Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import FluidAudio
import Testing
@testable import MuesliNativeApp

@Suite("Speaker print accumulator")
struct SpeakerPrintAccumulatorTests {
    @Test("speech duration weights the accumulated voice centroid")
    func durationWeighting() throws {
        var accumulator = SpeakerPrintAccumulator()
        accumulator.add([
            segment("1", embedding: axis(0), start: 0, end: 2),
            segment("1", embedding: axis(1), start: 2, end: 3),
        ], windowStart: 0, windowEnd: 10)
        let entry = try #require(accumulator.prints()["1"])
        #expect(isClose(entry.speechSeconds, 3))
        #expect(entry.embedding.count == 256)
        #expect(isClose(Double(entry.embedding[0]), 0.8944))
        #expect(isClose(Double(entry.embedding[1]), 0.4472))
        #expect(entry.embedding.dropFirst(2).allSatisfy { $0 == 0 })
    }

    @Test("a segment crossing the window boundary counts only its clipped seconds")
    func clipping() throws {
        var accumulator = SpeakerPrintAccumulator()
        accumulator.add([segment("1", embedding: axis(0), start: 8, end: 14)],
                        windowStart: 10, windowEnd: 12)
        let entry = try #require(accumulator.prints()["1"])
        #expect(isClose(entry.speechSeconds, 2))
        #expect(isClose(entry.longestStart, 10))
        #expect(isClose(entry.longestEnd, 12))
    }

    @Test("separate add calls accumulate into one entry per speaker")
    func severalWindows() throws {
        var accumulator = SpeakerPrintAccumulator()
        accumulator.add([segment("1", embedding: axis(0), start: 0, end: 1)],
                        windowStart: 0, windowEnd: 10)
        accumulator.add([segment("1", embedding: axis(0), start: 10, end: 15)],
                        windowStart: 10, windowEnd: 20)
        accumulator.add([segment("1", embedding: axis(0), start: 20, end: 22)],
                        windowStart: 20, windowEnd: 30)
        let entries = accumulator.prints()
        #expect(entries.count == 1)
        let entry = try #require(entries["1"])
        #expect(isClose(entry.speechSeconds, 8))
        #expect(isClose(entry.longestStart, 10))
        #expect(isClose(entry.longestEnd, 15))
    }

    @Test("invalid embeddings are skipped and counted")
    func invalidEmbeddings() throws {
        var accumulator = SpeakerPrintAccumulator()
        // A vector without a direction cannot describe a voice: empty, wrong
        // length, non-finite and zero energy are all unusable.
        var nonFinite = axis(0)
        nonFinite[7] = .nan
        let invalid: [[Float]] = [
            [],
            [Float](repeating: 1, count: 128),
            nonFinite,
            [Float](repeating: 0, count: 256),
        ]
        for (offset, embedding) in invalid.enumerated() {
            accumulator.add([segment("1", embedding: embedding, start: 0, end: 1)],
                            windowStart: 0, windowEnd: 1)
            #expect(accumulator.skippedSegments == offset + 1)
        }
        accumulator.add([segment("2", embedding: axis(2), start: 0, end: 1)],
                        windowStart: 0, windowEnd: 1)
        #expect(accumulator.skippedSegments == invalid.count)
        #expect(accumulator.prints()["1"] == nil)
        let other = try #require(accumulator.prints()["2"])
        #expect(isClose(other.speechSeconds, 1))
    }

    @Test("unaddressable or empty ranges are ignored silently")
    func ignoredSegments() {
        var accumulator = SpeakerPrintAccumulator()
        accumulator.add([segment("", embedding: axis(0), start: 0, end: 1)],
                        windowStart: 0, windowEnd: 10)
        accumulator.add([segment("1", embedding: axis(0), start: 5, end: 5)],
                        windowStart: 0, windowEnd: 10)
        accumulator.add([segment("2", embedding: axis(1), start: 12, end: 13)],
                        windowStart: 0, windowEnd: 10)
        #expect(accumulator.skippedSegments == 0)
        #expect(accumulator.prints().isEmpty)
    }

    @Test("every print embedding has unit length")
    func unitLength() {
        var accumulator = SpeakerPrintAccumulator()
        accumulator.add([
            segment("1", embedding: axis(0), start: 0, end: 2),
            segment("1", embedding: axis(1), start: 2, end: 3),
            segment("2", embedding: axis(2), start: 3, end: 5),
            segment("3", embedding: [Float](repeating: 0.5, count: 256), start: 5, end: 6),
        ], windowStart: 0, windowEnd: 10)
        let entries = accumulator.prints()
        #expect(entries.count == 3)
        for entry in entries.values {
            let squares = entry.embedding.reduce(0.0) { $0 + Double($1) * Double($1) }
            #expect(abs(squares - 1) < 0.0001)
        }
    }

    @Test("ten thousand segments of three speakers keep three entries")
    func largeMeeting() {
        let speakerIds = ["1", "2", "3"]
        let segmentCount = 10_000
        let windowSize = 10
        var accumulator = SpeakerPrintAccumulator()
        // Batching whole windows keeps clipping neutral, so the totals describe
        // the entire meeting rather than the first ten seconds of it.
        for windowStart in stride(from: 0, to: segmentCount, by: windowSize) {
            var segments: [TimedSpeakerSegment] = []
            for index in windowStart..<(windowStart + windowSize) {
                let voice = index % speakerIds.count
                segments.append(segment(speakerIds[voice], embedding: axis(voice),
                                        start: Float(index), end: Float(index + 1)))
            }
            accumulator.add(segments, windowStart: Double(windowStart),
                            windowEnd: Double(windowStart + windowSize))
        }
        let entries = accumulator.prints()
        #expect(entries.count == 3)
        #expect(abs(entries.values.reduce(0.0) { $0 + $1.speechSeconds } - Double(segmentCount)) < 0.0001)
    }

    @Test("print keys equal the speaker ids of the clipped segments")
    func keyParity() {
        let windowStart = 0.0
        let windowEnd = 10.0
        var accumulator = SpeakerPrintAccumulator()
        let segments = [
            segment("1", embedding: axis(0), start: 1, end: 3),
            segment("2", embedding: axis(1), start: 3, end: 5),
            segment("3", embedding: axis(2), start: 5, end: 7),
            segment("1", embedding: axis(0), start: 7, end: 9),
            segment("", embedding: axis(0), start: 2, end: 4),
            segment("4", embedding: axis(1), start: 12, end: 13),
        ]
        accumulator.add(segments, windowStart: windowStart, windowEnd: windowEnd)
        // Both paths judge from the same window bounds, so their keys must agree.
        // The segment after the window owns an id no other segment uses, so its key
        // can only appear by ignoring those bounds.
        let clipped = RecordedAudioDiarizationSession.clippedSegments(segments, start: windowStart, end: windowEnd)
        #expect(accumulator.prints()["4"] == nil)
        #expect(Set(accumulator.prints().keys) == Set(clipped.map(\.speakerId)))
    }

    private func segment(_ speakerId: String, embedding: [Float], start: Float, end: Float) -> TimedSpeakerSegment {
        TimedSpeakerSegment(speakerId: speakerId, embedding: embedding,
                            startTimeSeconds: start, endTimeSeconds: end, qualityScore: 1)
    }

    private func axis(_ index: Int, dimension: Int = 256) -> [Float] {
        var values = [Float](repeating: 0, count: dimension)
        values[index] = 1
        return values
    }

    private func isClose(_ lhs: Double, _ rhs: Double) -> Bool {
        abs(lhs - rhs) < 0.0001
    }
}
