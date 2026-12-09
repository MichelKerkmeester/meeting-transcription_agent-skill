// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Alignment Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker backfill alignment")
struct SpeakerBackfillAlignmentTests {

    // Wraps the aligner so each test states only its fixture and the
    // thresholds it deliberately varies.
    private func aligned(
        segments: [(speakerID: String, start: Double, end: Double)],
        lines: [(label: String, start: Double)],
        endingAt transcriptEnd: Double,
        minimumShare: Double = SpeakerBackfillService.minimumShare,
        minimumSeconds: Double = SpeakerBackfillService.minimumSeconds
    ) -> [String: String] {
        SpeakerBackfillAlignment.align(
            rawSegments: segments,
            labelLines: lines,
            transcriptEnd: transcriptEnd,
            minimumShare: minimumShare,
            minimumSeconds: minimumSeconds
        )
    }

    @Test("a clear majority maps each speaker to its label")
    func clearMajorityMapsBothSpeakers() {
        // Each label holds twice the duration floor and each speaker talks only
        // inside its own label.
        let width = SpeakerBackfillService.minimumSeconds * 2
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: width),
                (speakerID: "b", start: width, end: width * 2),
            ],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: width),
            ],
            endingAt: width * 2
        )
        #expect(result == ["a": "Speaker 1", "b": "Speaker 2"])
    }

    @Test("several lines of one label add up for a single speaker")
    func repeatedLabelOverSeveralLinesAddsUp() {
        // Each line holds half the duration floor, so the label needs both of
        // its lines to reach it.
        let half = SpeakerBackfillService.minimumSeconds / 2
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: half),
                (speakerID: "a", start: half * 4, end: half * 5),
            ],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: half * 2),
                (label: "Speaker 1", start: half * 4),
            ],
            endingAt: half * 5
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("a speaker outside every label span maps nothing")
    func noOverlapMapsNothing() {
        // The speech starts where the span of the last line ends.
        let width = SpeakerBackfillService.minimumSeconds * 2
        let result = aligned(
            segments: [(speakerID: "a", start: width * 2, end: width * 3)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: width),
            ],
            endingAt: width * 2
        )
        #expect(result == [:])
    }

    @Test("an even split between two labels maps nothing")
    func evenSplitMapsNothing() {
        // The share floor stays under the half this speaker holds, so only the
        // even split itself can keep the label off.
        let unit = SpeakerBackfillService.minimumSeconds
        let result = aligned(
            segments: [(speakerID: "a", start: unit, end: unit * 3)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: unit * 2),
            ],
            endingAt: unit * 4,
            minimumShare: SpeakerBackfillService.minimumShare / 2
        )
        #expect(result == [:])
    }

    @Test("a share under the minimum maps nothing")
    func shareUnderMinimumMapsNothing() {
        // The leading label holds a little under the share floor of the speech,
        // and the two trailing labels split the rest too thinly to lead.
        let total = SpeakerBackfillService.minimumSeconds * 4
        let leading = total * (SpeakerBackfillService.minimumShare - 0.05)
        let trailing = total - leading
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: total)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: leading),
                (label: "Speaker 3", start: leading + trailing / 2),
            ],
            endingAt: total,
            minimumShare: SpeakerBackfillService.minimumShare
        )
        #expect(result == [:])
    }

    @Test("a share exactly at the minimum maps")
    func shareAtMinimumMaps() {
        // The leading label covers exactly the share floor of the speech, and the
        // two trailing labels hold the rest too thinly to lead.
        let total = SpeakerBackfillService.minimumSeconds * 5
        let leading = total * SpeakerBackfillService.minimumShare
        let trailing = (total - leading) / 2
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: total)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: leading),
                (label: "Speaker 3", start: leading + trailing),
            ],
            endingAt: total,
            minimumShare: SpeakerBackfillService.minimumShare
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("a reserved label never maps and still counts in the share")
    func reservedLabelNeverMapsAndCountsInShare() {
        // The reserved span fills the larger part of the speaker, so the named
        // label keeps only half of the share floor and stays unassigned.
        let total = SpeakerBackfillService.minimumSeconds * 4
        let reservedLength = total * (1 - SpeakerBackfillService.minimumShare / 2)
        let lines: [(label: String, start: Double)] = [
            (label: "Others", start: 0),
            (label: "Speaker 1", start: reservedLength),
        ]

        let whole = aligned(
            segments: [(speakerID: "a", start: 0, end: total)],
            lines: lines,
            endingAt: total
        )
        #expect(whole == [:])

        let reservedOnly = aligned(
            segments: [(speakerID: "b", start: 0, end: SpeakerBackfillService.minimumSeconds)],
            lines: lines,
            endingAt: total
        )
        #expect(reservedOnly == [:])
    }

    @Test("speech shorter than the minimum duration maps nothing")
    func speechUnderMinimumSecondsMapsNothing() {
        // Half a second short of the floor the aligner runs at, which the fixture
        // reads from the service itself.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: SpeakerBackfillService.minimumSeconds - 0.5)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: SpeakerBackfillService.minimumSeconds * 4
        )
        #expect(result == [:])
    }

    @Test("speech exactly at the minimum duration maps")
    func speechAtMinimumSecondsMaps() {
        // The speech sits on the duration floor the service aligns at, and the
        // single label covers all of it.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: SpeakerBackfillService.minimumSeconds)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: SpeakerBackfillService.minimumSeconds * 4,
            minimumSeconds: SpeakerBackfillService.minimumSeconds
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("speech under the production floor maps nothing")
    func speechUnderProductionFloorMapsNothing() {
        // The aligner runs at the production floors, so this stretch of speech
        // stays half a second short of the duration one.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: SpeakerBackfillService.minimumSeconds - 0.5)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: SpeakerBackfillService.minimumSeconds * 4,
            minimumSeconds: SpeakerBackfillService.minimumSeconds
        )
        #expect(result == [:])
    }

    @Test("a long speech with a short labelled overlap maps nothing")
    func longSpeechWithShortLabelledOverlapMapsNothing() {
        // The speaker talks past the duration floor, but the leading label covers
        // only nine tenths of it.
        let unit = SpeakerBackfillService.minimumSeconds
        let leading = unit * 0.9
        let total = unit * 1.1
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: total)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: leading),
            ],
            endingAt: total
        )
        #expect(result == [:])
    }

    @Test("one label goes to at most one speaker")
    func oneLabelGoesToOneSpeaker() {
        let unit = SpeakerBackfillService.minimumSeconds
        let lines: [(label: String, start: Double)] = [(label: "Speaker 1", start: 0)]

        // Both speakers clear the floors, so the longer one takes the label.
        let unequal = aligned(
            segments: [
                (speakerID: "a", start: 0, end: unit * 4),
                (speakerID: "b", start: unit * 4, end: unit * 6),
            ],
            lines: lines,
            endingAt: unit * 6
        )
        #expect(unequal == ["a": "Speaker 1"])

        let tie = aligned(
            segments: [
                (speakerID: "a", start: 0, end: unit * 3),
                (speakerID: "b", start: unit * 3, end: unit * 6),
            ],
            lines: lines,
            endingAt: unit * 6
        )
        #expect(tie == [:])
    }

    @Test("a local speaker label maps like a system label")
    func localSpeakerLabelMapsLikeSystemLabel() {
        let unit = SpeakerBackfillService.minimumSeconds
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: unit * 2)],
            lines: [
                (label: "Local speaker 1", start: 0),
                (label: "You", start: unit * 3),
            ],
            endingAt: unit * 6
        )
        #expect(result == ["a": "Local speaker 1"])
    }

    @Test("invalid segments and an open ended recording are ignored")
    func invalidInputIsIgnored() {
        let unit = SpeakerBackfillService.minimumSeconds
        let lines: [(label: String, start: Double)] = [(label: "Speaker 1", start: 0)]

        let allInvalid = aligned(
            segments: [
                (speakerID: "", start: 0, end: unit * 2),
                (speakerID: "a", start: unit * 4, end: unit * 2),
                (speakerID: "b", start: Double.nan, end: unit * 2),
                (speakerID: "c", start: 0, end: Double.infinity),
            ],
            lines: lines,
            endingAt: unit * 8
        )
        #expect(allInvalid == [:])

        let oneValid = aligned(
            segments: [
                (speakerID: "", start: 0, end: unit * 2),
                (speakerID: "a", start: 0, end: unit * 8),
            ],
            lines: lines,
            endingAt: unit * 8
        )
        #expect(oneValid == ["a": "Speaker 1"])

        let openEnded = aligned(
            segments: [(speakerID: "a", start: 0, end: unit * 8)],
            lines: lines,
            endingAt: Double.infinity
        )
        #expect(openEnded == [:])
    }

    @Test("lines given out of order are sorted before they are aligned")
    func unsortedLinesAreSorted() {
        let width = SpeakerBackfillService.minimumSeconds * 2
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: width),
                (speakerID: "b", start: width, end: width * 2),
            ],
            lines: [
                (label: "Speaker 2", start: width),
                (label: "Speaker 1", start: 0),
            ],
            endingAt: width * 2
        )
        #expect(result == ["a": "Speaker 1", "b": "Speaker 2"])
    }

    @Test("a zero length span is dropped and the later line keeps the time")
    func sameStartLeavesTheSpanToTheLaterLine() {
        // Two labels stamped at the same second leave the first without time, so
        // the label of the second one covers the speaker.
        let unit = SpeakerBackfillService.minimumSeconds
        let result = aligned(
            segments: [(speakerID: "a", start: unit, end: unit * 3)],
            lines: [
                (label: "Speaker 1", start: unit),
                (label: "Speaker 2", start: unit),
                (label: "Speaker 3", start: unit * 3),
            ],
            endingAt: unit * 4
        )
        #expect(result == ["a": "Speaker 2"])
    }
}
