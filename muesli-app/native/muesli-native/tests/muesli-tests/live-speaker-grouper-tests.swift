// ───────────────────────────────────────────────────────────────
// MODULE: Live Speaker Grouper Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

// Matrix axes: chunk count (under, at candidateSegments), chunk seconds (under, at
// candidateSeconds), similarity to a joined centroid (above, below groupingSimilarity), group
// capacity (under, at maximumVoices), embedding scale (unit, scaled by five), seconds (positive,
// negative, non-finite), accessor index (known, unknown).
// Adversarial rows: zero vector, empty vector, nan component, negative seconds, non-finite
// seconds, wrong dimension after the first accepted embedding, a full group table.

@Suite("Live speaker grouper")
struct LiveSpeakerGrouperTests {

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

    // One-hot vector naming one synthetic voice direction.
    private func axis(_ index: Int, dimension: Int = 8) -> [Float] {
        var values = [Float](repeating: 0, count: dimension)
        values[index] = 1
        return values
    }

    private func dot(_ lhs: [Float], _ rhs: [Float]) -> Float {
        zip(lhs, rhs).reduce(Float(0)) { $0 + $1.0 * $1.1 }
    }

    private func norm(_ values: [Float]) -> Float {
        dot(values, values).squareRoot()
    }

    private func isClose(_ lhs: Double?, _ rhs: Double) -> Bool {
        guard let lhs else { return false }
        return abs(lhs - rhs) < 1e-9
    }

    private func makeGrouper(
        groupingSimilarity: Float = 0.6,
        candidateSegments: Int = 3,
        candidateSeconds: Double = 8,
        maximumVoices: Int = 32
    ) -> LiveSpeakerGrouper {
        LiveSpeakerGrouper(
            groupingSimilarity: groupingSimilarity,
            candidateSegments: candidateSegments,
            candidateSeconds: candidateSeconds,
            maximumVoices: maximumVoices
        )
    }

    @Test("interleaved chunks confirm two voices with distinct indexes")
    func twoVoicesInterleaved() throws {
        var grouper = makeGrouper()

        let firstA = grouper.add(embedding: axis(0), seconds: 2)
        let firstB = grouper.add(embedding: axis(1), seconds: 2)
        let secondA = grouper.add(embedding: axis(0), seconds: 2)
        let secondB = grouper.add(embedding: axis(1), seconds: 2)
        let thirdA = grouper.add(embedding: axis(0), seconds: 2)
        let thirdB = grouper.add(embedding: axis(1), seconds: 2)

        #expect(firstA == nil)
        #expect(firstB == nil)
        #expect(secondA == nil)
        #expect(secondB == nil)

        let voiceA = try #require(thirdA)
        let voiceB = try #require(thirdB)
        #expect(voiceA == 0)
        #expect(voiceB == 1)
        #expect(voiceA != voiceB)
        #expect(grouper.voiceCount == 2)
        #expect(isClose(grouper.seconds(of: voiceA), 6))
        #expect(isClose(grouper.seconds(of: voiceB), 6))
    }

    @Test("a candidate is confirmed once its accumulated seconds reach the floor")
    func candidateSecondsHold() throws {
        var grouper = makeGrouper(candidateSegments: 10, candidateSeconds: 8)

        let first = grouper.add(embedding: axis(0), seconds: 5)
        #expect(first == nil)

        let added = grouper.add(embedding: axis(0), seconds: 5)
        let confirmed = try #require(added)
        #expect(confirmed == 0)
        #expect(grouper.voiceCount == 1)
        #expect(isClose(grouper.seconds(of: 0), 10))
    }

    @Test("ten near chunks join one voice and keep their summed seconds")
    func singleVoiceAccumulates() {
        var grouper = makeGrouper()
        var outcomes: [Int?] = []
        var expectedSeconds = 0.0

        for index in 0..<10 {
            let seconds = index < 5 ? 1.0 : 2.0
            expectedSeconds += seconds
            let outcome = grouper.add(
                embedding: vector(cosine: 0.9, axis: 0, rest: 1 + index % 7),
                seconds: seconds
            )
            outcomes.append(outcome)
        }

        #expect(outcomes[0] == nil)
        #expect(outcomes[1] == nil)
        #expect(outcomes.dropFirst(2).allSatisfy { $0 == 0 })
        #expect(grouper.voiceCount == 1)
        #expect(isClose(grouper.seconds(of: 0), expectedSeconds))
    }

    @Test("a chunk under the grouping floor opens a candidate and confirms no voice")
    func belowGroupingFloor() {
        var grouper = makeGrouper()
        for _ in 0..<3 {
            _ = grouper.add(embedding: axis(0), seconds: 2)
        }
        #expect(grouper.voiceCount == 1)
        let secondsBefore = grouper.seconds(of: 0)

        let weak = grouper.add(embedding: vector(cosine: 0.3, axis: 0, rest: 1), seconds: 2)

        #expect(weak == nil)
        #expect(grouper.voiceCount == 1)
        #expect(grouper.seconds(of: 0) == secondsBefore)

        // The chunk opened a candidate, so two more in its direction confirm it where a fresh
        // direction still needs three.
        let joined = grouper.add(embedding: vector(cosine: 0.3, axis: 0, rest: 1), seconds: 2)
        #expect(joined == nil)
        let confirmed = grouper.add(embedding: vector(cosine: 0.3, axis: 0, rest: 1), seconds: 2)
        #expect(confirmed == 1)
        #expect(grouper.voiceCount == 2)
        #expect(isClose(grouper.seconds(of: 1), 6))

        let freshFirst = grouper.add(embedding: axis(2), seconds: 2)
        let freshSecond = grouper.add(embedding: axis(2), seconds: 2)
        #expect(freshFirst == nil)
        #expect(freshSecond == nil)
        #expect(grouper.voiceCount == 2)
    }

    @Test("degenerate embeddings and invalid seconds change nothing")
    func degenerateInput() {
        var grouper = makeGrouper()
        for _ in 0..<3 {
            _ = grouper.add(embedding: axis(0), seconds: 2)
        }
        let voiceCountBefore = grouper.voiceCount
        let secondsBefore = grouper.seconds(of: 0)
        #expect(voiceCountBefore == 1)

        var nonFinite = axis(0)
        nonFinite[3] = .nan
        let zero = [Float](repeating: 0, count: 8)
        let empty: [Float] = []

        let zeroResult = grouper.add(embedding: zero, seconds: 2)
        let emptyResult = grouper.add(embedding: empty, seconds: 2)
        let nonFiniteResult = grouper.add(embedding: nonFinite, seconds: 2)
        let negativeResult = grouper.add(embedding: axis(0), seconds: -1)
        let infiniteResult = grouper.add(embedding: axis(0), seconds: .infinity)
        let nanResult = grouper.add(embedding: axis(0), seconds: .nan)

        #expect(zeroResult == nil)
        #expect(emptyResult == nil)
        #expect(nonFiniteResult == nil)
        #expect(negativeResult == nil)
        #expect(infiniteResult == nil)
        #expect(nanResult == nil)
        #expect(grouper.voiceCount == voiceCountBefore)
        #expect(grouper.seconds(of: 0) == secondsBefore)
    }

    @Test("a wrong dimension after the first accepted embedding is rejected")
    func wrongDimension() throws {
        var grouper = makeGrouper()

        let first = grouper.add(embedding: axis(0), seconds: 2)
        #expect(first == nil)

        let mismatched = grouper.add(embedding: axis(0, dimension: 7), seconds: 2)
        #expect(mismatched == nil)

        let second = grouper.add(embedding: axis(0), seconds: 2)
        #expect(second == nil)

        let added = grouper.add(embedding: axis(0), seconds: 2)
        let confirmed = try #require(added)
        #expect(confirmed == 0)
        #expect(grouper.voiceCount == 1)
        #expect(isClose(grouper.seconds(of: 0), 6))
    }

    @Test("the group table stops at maximumVoices and existing voices still answer")
    func capacityCap() {
        var grouper = makeGrouper(candidateSegments: 1, maximumVoices: 32)
        var outcomes: [Int?] = []

        for index in 0..<33 {
            let outcome = grouper.add(embedding: axis(index, dimension: 40), seconds: 1)
            outcomes.append(outcome)
        }

        for index in 0..<32 {
            #expect(outcomes[index] == index)
        }
        #expect(outcomes[32] == nil)
        #expect(grouper.voiceCount == 32)

        let existing = grouper.add(embedding: axis(5, dimension: 40), seconds: 1)
        #expect(existing == 5)
    }

    @Test("a full table recycles its oldest candidate and keeps the other voices")
    func fullTableRecyclesOldestCandidate() throws {
        // Two chunks confirm a voice, so a table of three holds one voice and two candidates.
        var grouper = makeGrouper(candidateSegments: 2, candidateSeconds: 100, maximumVoices: 3)

        let opening = grouper.add(embedding: axis(0), seconds: 1)
        #expect(opening == nil)
        let voiceA = grouper.add(embedding: axis(0), seconds: 1)
        #expect(voiceA == 0)
        let firstCandidate = grouper.add(embedding: axis(1), seconds: 1)
        #expect(firstCandidate == nil)
        let secondCandidate = grouper.add(embedding: axis(2), seconds: 1)
        #expect(secondCandidate == nil)
        #expect(grouper.voiceCount == 1)

        // The table is full, so the chunk takes the slot of the candidate touched longest ago.
        let recycledFirst = grouper.add(embedding: axis(3), seconds: 1)
        #expect(recycledFirst == nil)
        let recycled = grouper.add(embedding: axis(3), seconds: 1)
        #expect(recycled == 1)
        #expect(grouper.voiceCount == 2)

        let kept = try #require(grouper.centroid(of: 0))
        let fresh = try #require(grouper.centroid(of: 1))
        #expect(dot(kept, axis(0)) > 0.999)
        #expect(dot(fresh, axis(3)) > 0.999)
        #expect(dot(fresh, axis(2)) < 0.001)
        #expect(isClose(grouper.seconds(of: 0), 2))
        #expect(isClose(grouper.seconds(of: 1), 2))

        // The candidate the recycle left alone keeps its direction and confirms as the next voice.
        let survivor = grouper.add(embedding: axis(2), seconds: 1)
        #expect(survivor == 2)
        #expect(grouper.voiceCount == 3)
        #expect(isClose(grouper.seconds(of: 2), 2))
    }

    @Test("centroid is a unit direction between joined chunks and nil for unknown voices")
    func centroidAccessor() throws {
        var grouper = makeGrouper()
        let first = vector(cosine: 0.9, axis: 0, rest: 1)
        let second = vector(cosine: 0.9, axis: 0, rest: 2)
        let third = vector(cosine: 0.9, axis: 0, rest: 3)

        _ = grouper.add(embedding: first, seconds: 2)
        _ = grouper.add(embedding: second, seconds: 2)
        let added = grouper.add(embedding: third, seconds: 2)
        let confirmed = try #require(added)
        #expect(confirmed == 0)

        let centroid = try #require(grouper.centroid(of: 0))
        #expect(abs(norm(centroid) - 1) < 1e-4)
        #expect(dot(centroid, first) > 0)
        #expect(dot(centroid, first) < 1)
        #expect(dot(centroid, second) > 0)
        #expect(dot(centroid, second) < 1)
        #expect(centroid[1] > 0)
        #expect(centroid[2] > 0)
        #expect(centroid[1] < first[1])

        #expect(grouper.centroid(of: -1) == nil)
        #expect(grouper.centroid(of: grouper.voiceCount) == nil)
    }

    @Test("scaling an embedding does not change the grouping")
    func scaleInvariance() {
        let chunks: [(embedding: [Float], seconds: Double)] = [
            (axis(0), 2),
            (axis(1), 2),
            (axis(0), 2),
            (axis(1), 2),
            (axis(0), 2),
            (axis(1), 2),
            (vector(cosine: 0.3, axis: 1, rest: 3), 2),
        ]

        var plain = makeGrouper()
        var scaled = makeGrouper()
        var plainOutcomes: [Int?] = []
        var scaledOutcomes: [Int?] = []

        for chunk in chunks {
            plainOutcomes.append(plain.add(embedding: chunk.embedding, seconds: chunk.seconds))
            let widened = chunk.embedding.map { $0 * 5 }
            scaledOutcomes.append(scaled.add(embedding: widened, seconds: chunk.seconds))
        }

        #expect(plainOutcomes == scaledOutcomes)
        #expect(plain.voiceCount == 2)
        #expect(scaled.voiceCount == 2)

        let plainCentroid = plain.centroid(of: 0) ?? []
        let scaledCentroid = scaled.centroid(of: 0) ?? []
        #expect(plainCentroid.count == scaledCentroid.count)
        for (left, right) in zip(plainCentroid, scaledCentroid) {
            #expect(abs(left - right) < 1e-4)
        }
    }

    @Test("seconds sums per voice and is nil for unknown indexes")
    func secondsAccessor() {
        var grouper = makeGrouper()

        _ = grouper.add(embedding: axis(0), seconds: 1.5)
        _ = grouper.add(embedding: axis(0), seconds: 2.5)
        _ = grouper.add(embedding: axis(0), seconds: 3)

        #expect(isClose(grouper.seconds(of: 0), 7))
        #expect(grouper.seconds(of: -1) == nil)
        #expect(grouper.seconds(of: grouper.voiceCount) == nil)
    }
}
