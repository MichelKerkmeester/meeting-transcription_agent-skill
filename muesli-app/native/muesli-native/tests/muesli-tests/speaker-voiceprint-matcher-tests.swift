// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Voiceprint Matcher Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

// Matrix axes: score (below suggest, between floors, above automatic), margin (under, over),
// model key (same, other), dimension (same, other), rejection (yes, no), lock (yes, no),
// label (generic, reserved), conflict (one label, two labels for one person).
// Adversarial rows: zero vector, non-finite value, wrong dimension, other model key. 18 tests.

@Suite("Speaker voiceprint matcher")
struct SpeakerVoiceprintMatcherTests {

    // Unit vector whose cosine to axis `a` is `c`, with the rest on axis `b`.
    private func vector(
        cosine c: Float,
        axis a: Int = 0,
        rest b: Int = 1,
        dimension: Int = SpeakerVoiceprintModel.dimension
    ) -> [Float] {
        var values = [Float](repeating: 0, count: dimension)
        values[a] = c
        values[b] = (1 - c * c).squareRoot()
        return values
    }

    private func sample(
        _ embedding: [Float],
        modelKey: String = SpeakerVoiceprintModel.currentKey,
        speechSeconds: Double = 20
    ) -> SpeakerVoiceprintMatcher.PersonSamples.Sample {
        SpeakerVoiceprintMatcher.PersonSamples.Sample(
            embedding: embedding,
            modelKey: modelKey,
            speechSeconds: speechSeconds
        )
    }

    private func person(
        _ personID: String,
        embedding: [Float],
        modelKey: String = SpeakerVoiceprintModel.currentKey,
        speechSeconds: Double = 20
    ) -> SpeakerVoiceprintMatcher.PersonSamples {
        SpeakerVoiceprintMatcher.PersonSamples(
            personID: personID,
            samples: [sample(embedding, modelKey: modelKey, speechSeconds: speechSeconds)]
        )
    }

    private func person(
        _ personID: String,
        samples: [SpeakerVoiceprintMatcher.PersonSamples.Sample]
    ) -> SpeakerVoiceprintMatcher.PersonSamples {
        SpeakerVoiceprintMatcher.PersonSamples(personID: personID, samples: samples)
    }

    private func candidate(
        _ label: String,
        _ embedding: [Float],
        modelKey: String = SpeakerVoiceprintModel.currentKey,
        speechSeconds: Double = 30
    ) -> SpeakerVoiceprintMatcher.Candidate {
        SpeakerVoiceprintMatcher.Candidate(
            label: label,
            route: .system,
            embedding: embedding,
            modelKey: modelKey,
            speechSeconds: speechSeconds
        )
    }

    private func match(
        candidates: [SpeakerVoiceprintMatcher.Candidate],
        people: [SpeakerVoiceprintMatcher.PersonSamples],
        rejected: [String: Set<String>] = [:],
        locked: Set<String> = [],
        autoNamingEnabled: Bool = true
    ) -> [String: SpeakerVoiceprintMatcher.Outcome] {
        SpeakerVoiceprintMatcher.match(
            candidates: candidates,
            people: people,
            rejectedPersonIDsByLabel: rejected,
            lockedLabels: locked,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(),
            autoNamingEnabled: autoNamingEnabled
        )
    }

    private func named(
        _ outcome: SpeakerVoiceprintMatcher.Outcome?
    ) -> (personID: String, score: Float)? {
        guard let outcome else { return nil }
        switch outcome {
        case let .suggest(personID, score), let .auto(personID, score):
            return (personID, score)
        case .none:
            return nil
        }
    }

    private func isAuto(_ outcome: SpeakerVoiceprintMatcher.Outcome?) -> Bool {
        guard let outcome else { return false }
        if case .auto = outcome { return true }
        return false
    }

    private func isUnnamed(_ outcome: SpeakerVoiceprintMatcher.Outcome?) -> Bool {
        guard let outcome else { return false }
        if case .none = outcome { return true }
        return false
    }

    // Fixed-seed generator so the invariant row stays reproducible.
    private struct SeededGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            self.state = seed
        }

        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state
        }

        mutating func float(in range: ClosedRange<Float>) -> Float {
            let unit = Float(next() >> 40) / Float(1 << 24)
            return range.lowerBound + unit * (range.upperBound - range.lowerBound)
        }
    }

    private func randomVector(_ generator: inout SeededGenerator) -> [Float] {
        var values: [Float] = []
        values.reserveCapacity(SpeakerVoiceprintModel.dimension)
        for _ in 0..<SpeakerVoiceprintModel.dimension {
            values.append(generator.float(in: -1...1))
        }
        return values
    }

    @Test("cosine similarity handles degenerate and mismatched input")
    func cosineSimilarityEdges() throws {
        let identical = try #require(
            SpeakerVoiceprintMatcher.cosineSimilarity([0.3, -0.7, 0.2], [0.3, -0.7, 0.2])
        )
        #expect(abs(identical - 1) < 0.001)

        let orthogonal = try #require(
            SpeakerVoiceprintMatcher.cosineSimilarity([1, 0, 0], [0, 1, 0])
        )
        #expect(abs(orthogonal) < 0.001)

        #expect(SpeakerVoiceprintMatcher.cosineSimilarity([], []) == nil)
        #expect(SpeakerVoiceprintMatcher.cosineSimilarity([1, 2], [1, 2, 3]) == nil)
        #expect(SpeakerVoiceprintMatcher.cosineSimilarity([0, 0], [1, 2]) == nil)
        #expect(SpeakerVoiceprintMatcher.cosineSimilarity([Float.nan, 1], [1, 2]) == nil)
        #expect(SpeakerVoiceprintMatcher.cosineSimilarity([1, Float.infinity], [1, 2]) == nil)
    }

    @Test("a score under the suggest floor stays unnamed")
    func scoreBelowSuggestFloor() {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 0.40))],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        #expect(isUnnamed(outcomes["Speaker 1"]))
    }

    @Test("a score between the floors suggests the person")
    func scoreBetweenFloors() throws {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 0.55))],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        let result = try #require(named(outcomes["Speaker 1"]))
        #expect(result.personID == "person-a")
        #expect(abs(result.score - 0.55) < 0.001)
        #expect(!isAuto(outcomes["Speaker 1"]))
    }

    @Test("a score above the automatic floor names the person when automatic naming is on")
    func scoreAboveAutomaticFloor() throws {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 0.80))],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        #expect(isAuto(outcomes["Speaker 1"]))
        let result = try #require(named(outcomes["Speaker 1"]))
        #expect(result.personID == "person-a")
        #expect(abs(result.score - 0.80) < 0.001)
    }

    @Test("the same score only suggests when automatic naming is off")
    func automaticNamingDisabled() throws {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 0.80))],
            people: [person("person-a", embedding: vector(cosine: 1))],
            autoNamingEnabled: false
        )
        #expect(!isAuto(outcomes["Speaker 1"]))
        let result = try #require(named(outcomes["Speaker 1"]))
        #expect(result.personID == "person-a")
        #expect(abs(result.score - 0.80) < 0.001)
    }

    @Test("a narrow lead between two people stays unnamed")
    func marginUnder() {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [
                person("person-a", embedding: vector(cosine: 0.80)),
                person("person-b", embedding: vector(cosine: 0.78)),
            ]
        )
        #expect(isUnnamed(outcomes["Speaker 1"]))
    }

    @Test("a clear lead over the runner up names the leader")
    func marginOver() throws {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [
                person("person-a", embedding: vector(cosine: 0.80)),
                person("person-b", embedding: vector(cosine: 0.60)),
            ]
        )
        #expect(isAuto(outcomes["Speaker 1"]))
        let result = try #require(named(outcomes["Speaker 1"]))
        #expect(result.personID == "person-a")
        #expect(abs(result.score - 0.80) < 0.001)
    }

    @Test("samples stored under another model key are ignored")
    func otherModelKey() {
        let embedding = vector(cosine: 1)
        let other = match(
            candidates: [candidate("Speaker 1", embedding)],
            people: [person("person-a", embedding: embedding, modelKey: "other-model")]
        )
        #expect(isUnnamed(other["Speaker 1"]))

        let current = match(
            candidates: [candidate("Speaker 1", embedding)],
            people: [person("person-a", embedding: embedding)]
        )
        #expect(isAuto(current["Speaker 1"]))
    }

    @Test("a dimension mismatch never scores")
    func wrongDimension() {
        let sampleSide = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [person("person-a", embedding: vector(cosine: 1, dimension: 128))]
        )
        #expect(isUnnamed(sampleSide["Speaker 1"]))

        let candidateSide = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1, dimension: 128))],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        #expect(isUnnamed(candidateSide["Speaker 1"]))
    }

    @Test("a rejected person is never returned for that label")
    func rejectedPerson() {
        let candidates = [candidate("Speaker 1", vector(cosine: 1))]
        let rejected: [String: Set<String>] = ["Speaker 1": ["person-a"]]

        let belowFloor = match(
            candidates: candidates,
            people: [
                person("person-a", embedding: vector(cosine: 0.80)),
                person("person-b", embedding: vector(cosine: 0.30)),
            ],
            rejected: rejected
        )
        #expect(isUnnamed(belowFloor["Speaker 1"]))

        let replacement = match(
            candidates: candidates,
            people: [
                person("person-a", embedding: vector(cosine: 0.80)),
                person("person-b", embedding: vector(cosine: 0.70)),
            ],
            rejected: rejected
        )
        let result = named(replacement["Speaker 1"])
        #expect(result?.personID == "person-b")
        #expect(abs((result?.score ?? 0) - 0.70) < 0.001)
    }

    @Test("a locked label stays unnamed even with a perfect match")
    func lockedLabel() {
        let outcomes = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [person("person-a", embedding: vector(cosine: 1))],
            locked: ["Speaker 1"]
        )
        #expect(isUnnamed(outcomes["Speaker 1"]))
    }

    @Test("reserved labels are never named")
    func reservedLabels() {
        let labels = ["You", "Others", "Multiple speakers", "Unknown speaker", "Local speaker"]
        let outcomes = match(
            candidates: labels.map { candidate($0, vector(cosine: 1)) },
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        for label in labels {
            #expect(isUnnamed(outcomes[label]))
        }
        #expect(SpeakerVoiceprintMatcher.reservedLabels == Set(labels))
    }

    @Test("one person keeps only the strongest label")
    func conflictingLabels() throws {
        let outcomes = match(
            candidates: [
                candidate("Speaker 1", vector(cosine: 0.80)),
                candidate("Speaker 2", vector(cosine: 0.70)),
            ],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        let winner = try #require(named(outcomes["Speaker 1"]))
        #expect(winner.personID == "person-a")
        #expect(isUnnamed(outcomes["Speaker 2"]))
    }

    @Test("degenerate candidate vectors are never matched")
    func adversarialCandidates() {
        var nonFinite = vector(cosine: 1)
        nonFinite[5] = .nan
        let zero = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)

        let outcomes = match(
            candidates: [
                candidate("Speaker 1", zero),
                candidate("Speaker 2", nonFinite),
            ],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        #expect(isUnnamed(outcomes["Speaker 1"]))
        #expect(isUnnamed(outcomes["Speaker 2"]))
    }

    @Test("short candidate speech and short taught speech are not scored")
    func shortSpeech() {
        let shortCandidate = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1), speechSeconds: 2)],
            people: [person("person-a", embedding: vector(cosine: 1))]
        )
        #expect(isUnnamed(shortCandidate["Speaker 1"]))

        let shortSample = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [person("person-a", embedding: vector(cosine: 1), speechSeconds: 5)]
        )
        #expect(isUnnamed(shortSample["Speaker 1"]))
    }

    @Test("a person scores by their best usable sample")
    func bestSample() throws {
        let single = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [person("person-a", embedding: vector(cosine: 0.80))]
        )
        #expect(named(single["Speaker 1"])?.personID == "person-a")

        let paired = match(
            candidates: [candidate("Speaker 1", vector(cosine: 1))],
            people: [
                person("person-a", samples: [
                    sample(vector(cosine: 0.30)),
                    sample(vector(cosine: 0.80)),
                ])
            ]
        )
        let result = try #require(named(paired["Speaker 1"]))
        #expect(result.personID == "person-a")
        #expect(abs(result.score - 0.80) < 0.001)
    }

    @Test("every candidate label receives an outcome")
    func everyLabelAppears() {
        let candidates = [
            candidate("Speaker 1", vector(cosine: 0.80)),
            candidate("Speaker 2", vector(cosine: 1), speechSeconds: 1),
            candidate("Speaker 3", vector(cosine: 0.80)),
            candidate("Unknown speaker", vector(cosine: 1)),
            candidate("Speaker 4", [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)),
        ]
        let outcomes = match(
            candidates: candidates,
            people: [person("person-a", embedding: vector(cosine: 1))],
            locked: ["Speaker 3"]
        )
        #expect(Set(outcomes.keys) == Set(candidates.map(\.label)))
    }

    @Test("seeded random input never names one person twice")
    func seededRandomInvariants() {
        let thresholds = SpeakerVoiceprintMatcher.Thresholds()
        var generator = SeededGenerator(seed: 0x5EED_1234)

        var people: [SpeakerVoiceprintMatcher.PersonSamples] = []
        var bases: [[Float]] = []
        for index in 0..<4 {
            let base = randomVector(&generator)
            bases.append(base)
            people.append(person("person-\(index)", embedding: base))
        }

        var candidates: [SpeakerVoiceprintMatcher.Candidate] = []
        for index in 0..<8 {
            let base = bases[index % bases.count]
            let noise = randomVector(&generator)
            let mixed = zip(base, noise).map { $0 * 0.75 + $1 * 0.25 }
            candidates.append(candidate("Speaker \(index + 1)", mixed))
        }

        let outcomes = match(candidates: candidates, people: people)
        #expect(outcomes.count == candidates.count)

        var namedPeople: Set<String> = []
        for outcome in outcomes.values {
            guard let result = named(outcome) else { continue }
            #expect(result.score >= thresholds.suggestSimilarity)
            if case let .auto(_, score) = outcome {
                #expect(score >= thresholds.autoSimilarity)
            }
            #expect(namedPeople.insert(result.personID).inserted)
        }
        #expect(!namedPeople.isEmpty)
    }
}
