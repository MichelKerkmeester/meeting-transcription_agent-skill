// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Alignment
// ───────────────────────────────────────────────────────────────
import Foundation

/// Relates the speaker ids of a fresh diarization run to the labels a saved
/// transcript already shows.
///
/// Re-diarizing a kept recording numbers its speakers anew, so a new voice
/// print cannot be attached until the two numberings are related. A speaker
/// keeps a label only when that label covers a clear majority of its speech and
/// beats every other label outright, and a label goes to at most one speaker.
/// Every less certain case maps to nothing, because a print attached to the
/// wrong person costs more than a print that stays unassigned.
public enum SpeakerBackfillAlignment {

    /// - Parameters:
    ///   - rawSegments: Speaker id and time range of each raw diarizer segment.
    ///   - labelLines: Label and start time of each transcript line, in order.
    ///   - transcriptEnd: End of the recording in seconds; closes the last span.
    ///   - minimumShare: Least share of a speaker's speech a label must cover.
    ///   - minimumSeconds: Least absolute overlap in seconds a label must have.
    /// - Returns: Raw speaker id to transcript label, for confident pairs only.
    public static func align(
        rawSegments: [(speakerID: String, start: Double, end: Double)],
        labelLines: [(label: String, start: Double)],
        transcriptEnd: Double,
        minimumShare: Double,
        minimumSeconds: Double
    ) -> [String: String] {
        guard transcriptEnd.isFinite else { return [:] }

        let spans = labelSpans(labelLines, endingAt: transcriptEnd)
        var totalBySpeaker: [String: Double] = [:]
        var overlapBySpeaker: [String: [String: Double]] = [:]

        for segment in rawSegments {
            guard !segment.speakerID.isEmpty else { continue }
            guard segment.start.isFinite, segment.end.isFinite else { continue }
            guard segment.end > segment.start else { continue }

            for span in spans {
                let overlap = max(0, min(segment.end, span.end) - max(segment.start, span.start))
                guard overlap > 0 else { continue }

                totalBySpeaker[segment.speakerID, default: 0] += overlap
                guard !SpeakerVoiceprintMatcher.reservedLabels.contains(span.label) else { continue }
                overlapBySpeaker[segment.speakerID, default: [:]][span.label, default: 0] += overlap
            }
        }

        var claimsByLabel: [String: [(speaker: String, overlap: Double)]] = [:]
        for speaker in totalBySpeaker.keys.sorted() {
            let total = totalBySpeaker[speaker] ?? 0
            guard total > 0 else { continue }
            guard let chosen = dominantLabel(overlapBySpeaker[speaker] ?? [:]) else { continue }
            guard chosen.overlap >= minimumSeconds else { continue }
            guard chosen.overlap / total >= minimumShare else { continue }
            claimsByLabel[chosen.label, default: []].append((speaker, chosen.overlap))
        }

        var aligned: [String: String] = [:]
        for label in claimsByLabel.keys.sorted() {
            let claims = claimsByLabel[label] ?? []
            guard let top = claims.map({ $0.overlap }).max() else { continue }
            let holders = claims.filter { $0.overlap == top }
            guard holders.count == 1, let keeper = holders.first else { continue }
            aligned[keeper.speaker] = label
        }
        return aligned
    }

    private struct LabelSpan {
        let label: String
        let start: Double
        let end: Double
    }

    /// Each line runs until the next line starts, and the last line runs until
    /// the recording ends. Empty spans are dropped: they can never overlap.
    private static func labelSpans(
        _ lines: [(label: String, start: Double)],
        endingAt transcriptEnd: Double
    ) -> [LabelSpan] {
        var ordered: [(offset: Int, label: String, start: Double)] = []
        for (offset, line) in lines.enumerated() where line.start.isFinite {
            ordered.append((offset, line.label, line.start))
        }
        // Sorting on the input offset as well keeps lines with one start in a
        // fixed order, so a span assignment never depends on sort stability.
        ordered.sort { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return lhs.offset < rhs.offset
        }

        var spans: [LabelSpan] = []
        for (index, line) in ordered.enumerated() {
            let end = index + 1 < ordered.count ? ordered[index + 1].start : transcriptEnd
            guard end > line.start else { continue }
            spans.append(LabelSpan(label: line.label, start: line.start, end: end))
        }
        return spans
    }

    /// The label with the largest overlap, returned only when it leads every
    /// other label outright; an even split has no winner.
    private static func dominantLabel(_ overlaps: [String: Double]) -> (label: String, overlap: Double)? {
        var best: (label: String, overlap: Double)?
        var runnerUp = 0.0
        for label in overlaps.keys.sorted() {
            let overlap = overlaps[label] ?? 0
            guard overlap > 0 else { continue }
            if let current = best, overlap <= current.overlap {
                runnerUp = max(runnerUp, overlap)
                continue
            }
            runnerUp = best?.overlap ?? 0
            best = (label, overlap)
        }
        guard let best, best.overlap > runnerUp else { return nil }
        return best
    }
}
