// ───────────────────────────────────────────────────────────────
// MODULE: System Chunk Purity
// ───────────────────────────────────────────────────────────────
import Foundation

/// Counts the live system-audio chunks that carry two or more diarized speakers,
/// so the cost of naming a whole chunk after a single voice can be measured.
public enum SystemChunkPurity {

    /// - Parameters:
    ///   - chunks: Time range of each live system-audio chunk of one meeting.
    ///   - segments: Speaker id and time range of each diarizer segment.
    ///   - minimumOverlapSeconds: A speaker needs more than this much summed speech in a chunk.
    /// - Returns: Every chunk counted, and how many of them held two speakers.
    public static func mixedChunkCount(
        chunks: [ClosedRange<Double>],
        segments: [(speakerID: String, start: Double, end: Double)],
        minimumOverlapSeconds: Double
    ) -> (total: Int, mixed: Int) {
        let total = chunks.count
        guard !chunks.isEmpty, !segments.isEmpty else { return (total, 0) }

        let threshold = minimumOverlapSeconds.isFinite && minimumOverlapSeconds > 0 ? minimumOverlapSeconds : 0
        var mixed = 0

        for chunk in chunks {
            // A chunk with no length covers no speech at all.
            guard chunk.lowerBound < chunk.upperBound else { continue }

            var overlapBySpeaker: [String: Double] = [:]
            for segment in segments {
                guard segment.start.isFinite, segment.end.isFinite else { continue }
                guard segment.end > segment.start else { continue }

                let overlap = max(0, min(chunk.upperBound, segment.end) - max(chunk.lowerBound, segment.start))
                guard overlap > 0 else { continue }
                overlapBySpeaker[segment.speakerID, default: 0] += overlap
            }

            var speakingSpeakers = 0
            for overlap in overlapBySpeaker.values {
                // A few stray seconds must not make a chunk mixed, so the overlap
                // has to beat the threshold rather than merely reach it.
                guard overlap > threshold else { continue }
                speakingSpeakers += 1
                if speakingSpeakers == 2 { break }
            }
            if speakingSpeakers == 2 { mixed += 1 }
        }

        return (total, mixed)
    }

    /// The log text of a count. It holds numbers only.
    public static func summary(total: Int, mixed: Int) -> String {
        return "chunks=\(total) mixed=\(mixed)"
    }
}
