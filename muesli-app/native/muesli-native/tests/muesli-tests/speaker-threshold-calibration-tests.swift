// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Threshold Calibration Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

@Suite("Speaker threshold calibration")
struct SpeakerThresholdCalibrationTests {

    // Unit vector carrying all its weight on one axis.
    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    // Unit vector whose cosine with axis 0 is the given similarity.
    private func blend(similarity: Float) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[0] = similarity
        values[1] = (1 - similarity * similarity).squareRoot()
        return values
    }

    private func sample(
        meeting: Int64,
        person: String,
        embedding: [Float],
        modelKey: String = SpeakerVoiceprintModel.currentKey
    ) -> (meetingID: Int64, personID: String, embedding: [Float], modelKey: String) {
        (meetingID: meeting, personID: person, embedding: embedding, modelKey: modelKey)
    }

    private func singleRow(
        _ rows: [SpeakerThresholdCalibration.Row]
    ) throws -> SpeakerThresholdCalibration.Row {
        try #require(rows.count == 1)
        return rows[0]
    }

    private func close(_ first: Double, _ second: Double) -> Bool {
        abs(first - second) < 0.0001
    }

    @Test("one row per step, in the order given")
    func oneRowPerStep() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 2, person: "person-a", embedding: basisVector(at: 0)),
            ],
            steps: [0.9, 0.5, 0.7],
            margin: 0.05
        )

        try #require(rows.count == 3)
        #expect(abs(rows[0].threshold - 0.9) < 0.0001)
        #expect(abs(rows[1].threshold - 0.5) < 0.0001)
        #expect(abs(rows[2].threshold - 0.7) < 0.0001)
    }

    @Test("empty steps return no rows and empty samples return zero rows")
    func emptyInputs() {
        let noSteps = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0))],
            steps: [],
            margin: 0.05
        )
        #expect(noSteps.isEmpty)

        let noSamples = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [],
            steps: [0.5, 0.7],
            margin: 0.05
        )
        #expect(noSamples.count == 2)
        for row in noSamples {
            #expect(row.total == 0)
            #expect(row.right == 0)
            #expect(row.wrong == 0)
            #expect(row.unnamed == 0)
        }
    }

    @Test("a clear voice is named right in every meeting")
    func clearVoiceNamedRight() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 2, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 3, person: "person-b", embedding: basisVector(at: 5)),
                sample(meeting: 4, person: "person-b", embedding: basisVector(at: 5)),
            ],
            steps: [0.5],
            margin: 0.05
        )

        let row = try singleRow(rows)
        #expect(row.right == 4)
        #expect(row.wrong == 0)
        #expect(row.unnamed == 0)
        #expect(row.total == 4)
        #expect(close(row.rightRate, 1))
    }

    @Test("a high threshold leaves voices unnamed")
    func highThresholdLeavesVoicesUnnamed() throws {
        let samples = [
            sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
            sample(meeting: 2, person: "person-a", embedding: blend(similarity: 0.7)),
        ]

        let high = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: samples,
            steps: [0.9],
            margin: 0.05
        )
        let highRow = try singleRow(high)
        #expect(highRow.unnamed == 2)
        #expect(highRow.right == 0)

        let low = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: samples,
            steps: [0.6],
            margin: 0.05
        )
        let lowRow = try singleRow(low)
        #expect(lowRow.right == 2)
        #expect(lowRow.unnamed == 0)
    }

    @Test("a confusable voice counts as wrong")
    func confusableVoiceCountsWrong() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 2, person: "person-b", embedding: blend(similarity: 0.9)),
            ],
            steps: [0.5],
            margin: 0.05
        )

        let row = try singleRow(rows)
        #expect(row.wrong == 2)
        #expect(row.right == 0)
    }

    @Test("a person's own meeting never teaches its samples")
    func ownMeetingNeverTeaches() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
            ],
            steps: [0.5],
            margin: 0.05
        )

        let row = try singleRow(rows)
        #expect(row.unnamed == 2)
        #expect(row.right == 0)
        #expect(row.wrong == 0)
    }

    @Test("a different model key never matches")
    func otherModelKeyNeverMatches() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(
                    meeting: 1,
                    person: "person-a",
                    embedding: basisVector(at: 0),
                    modelKey: "other-model"
                ),
                sample(meeting: 2, person: "person-a", embedding: basisVector(at: 0)),
            ],
            steps: [0.5],
            margin: 0.05
        )

        let row = try singleRow(rows)
        #expect(row.unnamed == 2)
        #expect(row.right == 0)
    }

    @Test("rates add up to one across the buckets")
    func ratesAddUpToOne() throws {
        let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [
                sample(meeting: 1, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 2, person: "person-a", embedding: basisVector(at: 0)),
                sample(meeting: 3, person: "person-b", embedding: blend(similarity: 0.6)),
                sample(meeting: 4, person: "person-b", embedding: basisVector(at: 5)),
            ],
            steps: [0.5],
            margin: 0.05
        )

        let row = try singleRow(rows)
        #expect(row.right > 0)
        #expect(row.wrong > 0)
        #expect(row.unnamed > 0)
        let sum = row.rightRate + row.wrongRate + row.unnamedRate
        #expect(close(sum, 1))

        let empty = SpeakerThresholdCalibration.leaveOneMeetingOut(
            samples: [],
            steps: [0.5],
            margin: 0.05
        )
        let emptyRow = try singleRow(empty)
        #expect(emptyRow.total == 0)
        #expect(emptyRow.rightRate == 0)
        #expect(emptyRow.wrongRate == 0)
        #expect(emptyRow.unnamedRate == 0)
    }

    @Test("rows hold counts only")
    func rowsHoldCountsOnly() {
        let row = SpeakerThresholdCalibration.Row(threshold: 0.5, right: 1, wrong: 2, unnamed: 3)
        let labels: [String?] = Mirror(reflecting: row).children.map { $0.label }
        let expected: [String?] = ["threshold", "right", "wrong", "unnamed"]
        #expect(labels == expected)
    }
}
