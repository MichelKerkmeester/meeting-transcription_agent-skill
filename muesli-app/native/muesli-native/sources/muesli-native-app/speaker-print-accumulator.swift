// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Print Accumulator
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation

struct SpeakerPrint: Sendable, Equatable {
    var embedding: [Float]
    var speechSeconds: Double
    var longestStart: Double
    var longestEnd: Double
}

/// A running voice centroid per speaker. Each segment is folded into one sum
/// vector, so memory grows with the number of voices and never with the number
/// of diarization windows a meeting produces.
struct SpeakerPrintAccumulator {
    static let defaultDimension = 256

    private struct State {
        var sum: [Double]
        var speechSeconds: Double
        var longestStart: Double
        var longestEnd: Double
    }

    let expectedDimension: Int
    private(set) var skippedSegments: Int
    private var states: [String: State] = [:]

    init(expectedDimension: Int = SpeakerPrintAccumulator.defaultDimension) {
        self.expectedDimension = expectedDimension
        self.skippedSegments = 0
    }

    mutating func add(_ segments: [TimedSpeakerSegment], windowStart: Double, windowEnd: Double) {
        for segment in segments {
            guard !segment.speakerId.isEmpty else { continue }
            let lower = max(windowStart, Double(segment.startTimeSeconds))
            let upper = min(windowEnd, Double(segment.endTimeSeconds))
            guard lower.isFinite, upper.isFinite, upper > lower else { continue }
            let duration = upper - lower
            guard let unit = Self.unitVector(segment.embedding, dimension: expectedDimension) else {
                skippedSegments += 1
                continue
            }
            var state = states[segment.speakerId]
                ?? State(sum: [Double](repeating: 0, count: expectedDimension),
                         speechSeconds: 0, longestStart: 0, longestEnd: 0)
            for index in 0..<expectedDimension {
                state.sum[index] += unit[index] * duration
            }
            state.speechSeconds += duration
            if duration > state.longestEnd - state.longestStart {
                state.longestStart = lower
                state.longestEnd = upper
            }
            states[segment.speakerId] = state
        }
    }

    /// A speaker is emitted only when its sum carries a direction. Opposing
    /// embeddings can cancel to zero, and a zero vector cannot identify a voice.
    func prints() -> [String: SpeakerPrint] {
        var result: [String: SpeakerPrint] = [:]
        for (speakerId, state) in states {
            let norm = Self.norm(state.sum)
            guard norm.isFinite, norm > 0 else { continue }
            result[speakerId] = SpeakerPrint(embedding: state.sum.map { Float($0 / norm) },
                                             speechSeconds: state.speechSeconds,
                                             longestStart: state.longestStart,
                                             longestEnd: state.longestEnd)
        }
        return result
    }

    /// Returns nil when the vector cannot describe a voice: wrong length, a
    /// non-finite value, or zero energy which has no direction to normalize.
    private static func unitVector(_ embedding: [Float], dimension: Int) -> [Double]? {
        guard dimension > 0, embedding.count == dimension else { return nil }
        var sum = 0.0
        for value in embedding {
            guard value.isFinite else { return nil }
            let sample = Double(value)
            sum += sample * sample
        }
        let length = sum.squareRoot()
        guard length.isFinite, length > 0 else { return nil }
        return embedding.map { Double($0) / length }
    }

    private static func norm(_ values: [Double]) -> Double {
        var sum = 0.0
        for value in values {
            sum += value * value
        }
        return sum.squareRoot()
    }
}
