// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Alignment Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

@Suite("Speaker backfill alignment")
struct SpeakerBackfillAlignmentTests {

    // Wraps the aligner so each test states only its fixture and the
    // thresholds it deliberately varies.
    private func aligned(
        segments: [(speakerID: String, start: Double, end: Double)],
        lines: [(label: String, start: Double)],
        endingAt transcriptEnd: Double,
        minimumShare: Double = 0.6,
        minimumSeconds: Double = 2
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
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: 9),
                (speakerID: "b", start: 10, end: 19),
            ],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 10),
            ],
            endingAt: 20
        )
        #expect(result == ["a": "Speaker 1", "b": "Speaker 2"])
    }

    @Test("several lines of one label add up for a single speaker")
    func repeatedLabelOverSeveralLinesAddsUp() {
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: 5),
                (speakerID: "a", start: 10, end: 15),
            ],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 5),
                (label: "Speaker 1", start: 10),
            ],
            endingAt: 15
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("a speaker outside every label span maps nothing")
    func noOverlapMapsNothing() {
        let result = aligned(
            segments: [(speakerID: "a", start: 30, end: 40)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 10),
            ],
            endingAt: 20
        )
        #expect(result == [:])
    }

    @Test("an even split between two labels maps nothing")
    func evenSplitMapsNothing() {
        // The share floor stays under the half this speaker holds, so only the
        // even split itself can keep the label off.
        let result = aligned(
            segments: [(speakerID: "a", start: 5, end: 15)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 10),
            ],
            endingAt: 20,
            minimumShare: 0.4
        )
        #expect(result == [:])
    }

    @Test("a share under the minimum maps nothing")
    func shareUnderMinimumMapsNothing() {
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 9)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 5),
            ],
            endingAt: 9,
            minimumShare: 0.6
        )
        #expect(result == [:])
    }

    @Test("a share exactly at the minimum maps")
    func shareAtMinimumMaps() {
        // The leading label covers exactly half of the speech, the floor itself.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 8)],
            lines: [
                (label: "Speaker 1", start: 0),
                (label: "Speaker 2", start: 4),
                (label: "Speaker 3", start: 6),
            ],
            endingAt: 8,
            minimumShare: 0.5
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("a reserved label never maps and still counts in the share")
    func reservedLabelNeverMapsAndCountsInShare() {
        let lines: [(label: String, start: Double)] = [
            (label: "Others", start: 0),
            (label: "Speaker 1", start: 10),
        ]

        // The reserved half fills the denominator, so the named label holds
        // only half of the speaker and stays unassigned.
        let whole = aligned(
            segments: [(speakerID: "a", start: 0, end: 20)],
            lines: lines,
            endingAt: 20
        )
        #expect(whole == [:])

        let reservedOnly = aligned(
            segments: [(speakerID: "b", start: 0, end: 9)],
            lines: lines,
            endingAt: 20
        )
        #expect(reservedOnly == [:])
    }

    @Test("speech shorter than the minimum duration maps nothing")
    func speechUnderMinimumSecondsMapsNothing() {
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 1.5)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: 10
        )
        #expect(result == [:])
    }

    @Test("speech exactly at the minimum duration maps")
    func speechAtMinimumSecondsMaps() {
        // Three seconds of speech is the floor the review aligns at, and the
        // single label covers all of it.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 3)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: 5,
            minimumSeconds: 3
        )
        #expect(result == ["a": "Speaker 1"])
    }

    @Test("speech under the production floor maps nothing")
    func speechUnderProductionFloorMapsNothing() {
        // The review aligns at a three second floor, so this stretch of speech
        // stays unassigned.
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 2.5)],
            lines: [(label: "Speaker 1", start: 0)],
            endingAt: 5,
            minimumSeconds: 3
        )
        #expect(result == [:])
    }

    @Test("one label goes to at most one speaker")
    func oneLabelGoesToOneSpeaker() {
        let lines: [(label: String, start: Double)] = [(label: "Speaker 1", start: 0)]

        let unequal = aligned(
            segments: [
                (speakerID: "a", start: 0, end: 8),
                (speakerID: "b", start: 8, end: 10),
            ],
            lines: lines,
            endingAt: 10,
            minimumShare: 0.5,
            minimumSeconds: 1
        )
        #expect(unequal == ["a": "Speaker 1"])

        let tie = aligned(
            segments: [
                (speakerID: "a", start: 0, end: 5),
                (speakerID: "b", start: 5, end: 10),
            ],
            lines: lines,
            endingAt: 10,
            minimumShare: 0.5,
            minimumSeconds: 1
        )
        #expect(tie == [:])
    }

    @Test("a local speaker label maps like a system label")
    func localSpeakerLabelMapsLikeSystemLabel() {
        let result = aligned(
            segments: [(speakerID: "a", start: 0, end: 9)],
            lines: [
                (label: "Local speaker 1", start: 0),
                (label: "You", start: 10),
            ],
            endingAt: 20
        )
        #expect(result == ["a": "Local speaker 1"])
    }

    @Test("invalid segments and an open ended recording are ignored")
    func invalidInputIsIgnored() {
        let lines: [(label: String, start: Double)] = [(label: "Speaker 1", start: 0)]

        let allInvalid = aligned(
            segments: [
                (speakerID: "", start: 0, end: 5),
                (speakerID: "a", start: 10, end: 5),
                (speakerID: "b", start: Double.nan, end: 5),
                (speakerID: "c", start: 0, end: Double.infinity),
            ],
            lines: lines,
            endingAt: 20
        )
        #expect(allInvalid == [:])

        let oneValid = aligned(
            segments: [
                (speakerID: "", start: 0, end: 5),
                (speakerID: "a", start: 0, end: 20),
            ],
            lines: lines,
            endingAt: 20
        )
        #expect(oneValid == ["a": "Speaker 1"])

        let openEnded = aligned(
            segments: [(speakerID: "a", start: 0, end: 20)],
            lines: lines,
            endingAt: Double.infinity
        )
        #expect(openEnded == [:])
    }

    @Test("lines given out of order are sorted before they are aligned")
    func unsortedLinesAreSorted() {
        let result = aligned(
            segments: [
                (speakerID: "a", start: 0, end: 9),
                (speakerID: "b", start: 10, end: 19),
            ],
            lines: [
                (label: "Speaker 2", start: 10),
                (label: "Speaker 1", start: 0),
            ],
            endingAt: 20
        )
        #expect(result == ["a": "Speaker 1", "b": "Speaker 2"])
    }
}
