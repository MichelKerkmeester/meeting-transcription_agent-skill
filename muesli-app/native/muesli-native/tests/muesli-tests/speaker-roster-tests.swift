// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Roster Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

@Suite("Speaker roster", .serialized)
struct SpeakerRosterTests {
    private let settings = SpeakerIdentitySettings(
        thresholds: SpeakerVoiceprintMatcher.Thresholds(suggestSimilarity: 0.50, autoSimilarity: 0.60)
    )

    @Test("lists the numbered labels of the transcript with their line counts and leaves reserved labels out")
    func listsTranscriptLabels() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))

        #expect(roster.labels.map(\.label) == ["Speaker 1", "Speaker 2"])
        #expect(roster.labels.map(\.lineCount) == [2, 1])
        #expect(roster.labels.allSatisfy { $0.appliedName == nil && $0.suggestions.isEmpty && !$0.locked })
    }

    @Test("a missing meeting has no roster")
    func missingMeeting() throws {
        let fixture = try SpeakerCLIFixture()
        #expect(try SpeakerRoster.build(meetingID: 999, store: fixture.store, settings: settings) == nil)
    }

    @Test("an applied user name shows its person, source and lock, and a suggestion shows its score and confidence")
    func appliedAndSuggested() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: ada)
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.55, batchID: "batch-x")

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))
        let first = try #require(roster.labels.first { $0.label == "Speaker 1" })
        let second = try #require(roster.labels.first { $0.label == "Speaker 2" })

        #expect(first.appliedName == "Ada Synthetic")
        #expect(first.appliedPersonID == ada)
        #expect(first.source == .user)
        #expect(first.locked)
        #expect(first.hasVoiceprint)
        #expect(second.appliedName == nil)
        let suggestion = try #require(second.suggestions.first)
        #expect(suggestion.personID == ben)
        #expect(suggestion.displayName == "Ben Synthetic")
        #expect(suggestion.score == 0.55)
        #expect(suggestion.confidence == .medium)
        #expect(suggestion.batchID == "batch-x")
    }

    @Test("confidence follows the two floors", arguments: [(Float(0.65), SpeakerRoster.Confidence.high), (Float(0.60), .high), (Float(0.55), .medium), (Float(0.50), .medium), (Float(0.40), .low)])
    func confidenceBands(score: Float, expected: SpeakerRoster.Confidence) throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: score)

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))
        #expect(roster.labels.first { $0.label == "Speaker 2" }?.suggestions.first?.confidence == expected)
    }

    // Floors away from the defaults, so a band fixed to the default values would put 0.60 in high
    // and 0.45 in low here.
    @Test("confidence follows the floors the settings carry", arguments: [(Float(0.75), SpeakerRoster.Confidence.high), (Float(0.60), .medium), (Float(0.45), .medium), (Float(0.44), .low)])
    func confidenceFollowsConfiguredFloors(score: Float, expected: SpeakerRoster.Confidence) throws {
        let configured = SpeakerIdentitySettings(
            thresholds: SpeakerVoiceprintMatcher.Thresholds(suggestSimilarity: 0.45, autoSimilarity: 0.75)
        )
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: score)

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: configured))
        #expect(roster.labels.first { $0.label == "Speaker 2" }?.suggestions.first?.confidence == expected)
    }

    @Test("a rejected person is listed and a person whose only name is an address shows no name")
    func rejectedAndIdentifierOnly() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let address = try fixture.person(in: meetingID, identifier: "contact:addr", name: "synthetic@example.invalid")
        try fixture.store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: ada)
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: address, score: 0.7)

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))
        let first = try #require(roster.labels.first { $0.label == "Speaker 1" })
        let second = try #require(roster.labels.first { $0.label == "Speaker 2" })

        #expect(first.rejected.map(\.personID) == [ada])
        #expect(first.rejected.first?.displayName == "Ada Synthetic")
        let suggestion = try #require(second.suggestions.first)
        #expect(suggestion.personID == address)
        #expect(suggestion.displayName == nil)
        #expect(suggestion.identifierOnly)
    }

    @Test("an applied person whose only name is an address shows no name and says so, and a confirmed print is told from an unconfirmed one")
    func appliedIdentifierOnlyAndConfirmedPrint() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let address = try fixture.person(in: meetingID, identifier: "contact:addr", name: "x@example.invalid")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: fixture.basis(1))
        // The operator confirms the address-only person onto the first label, which confirms its print.
        try fixture.store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: address)
        // A name the voice applied to the second label leaves its print unconfirmed.
        try fixture.store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID, route: .system, speakerLabel: "Speaker 2", personID: ada, score: 0.7,
                source: .voice, state: .applied, locked: false, batchID: nil
            )
        )

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))
        let first = try #require(roster.labels.first { $0.label == "Speaker 1" })
        let second = try #require(roster.labels.first { $0.label == "Speaker 2" })

        #expect(first.appliedPersonID == address)
        #expect(first.appliedName == nil)
        #expect(first.appliedIdentifierOnly)
        #expect(first.hasVoiceprint)
        #expect(first.voiceprintConfirmed)
        #expect(second.appliedPersonID == ada)
        #expect(second.appliedName == "Ada Synthetic")
        #expect(!second.appliedIdentifierOnly)
        #expect(second.hasVoiceprint)
        #expect(!second.voiceprintConfirmed)
    }

    @Test("a label that only a stored print or a name knows is listed with the route of its row, and a bare local label with the microphone")
    func labelsFromRows() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting(transcript: "[10:00:01] Speaker 1: synthetic\n[10:00:02] Local speaker 2: synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Local speaker 1", route: .microphone, embedding: fixture.basis(1))

        let roster = try #require(try SpeakerRoster.build(meetingID: meetingID, store: fixture.store, settings: settings))
        let local = try #require(roster.labels.first { $0.label == "Local speaker 1" })

        #expect(local.route == .microphone)
        #expect(local.lineCount == 0)
        #expect(roster.labels.first { $0.label == "Speaker 1" }?.route == .system)
        // A local label with no print and no name falls back to the microphone, where local voices are.
        let bare = try #require(roster.labels.first { $0.label == "Local speaker 2" })
        #expect(bare.route == .microphone)
        #expect(bare.lineCount == 1)
    }
}

@Suite("Speaker review store reads", .serialized)
struct SpeakerReviewStoreReadTests {
    @Test("batches list only the mixed route prints of a review, with their counts and start")
    func listsReviewBatches() throws {
        let fixture = try SpeakerCLIFixture()
        let first = try fixture.meeting(title: "One")
        let second = try fixture.meeting(title: "Two")
        let ben = try fixture.person(in: first, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: first, label: "Speaker 1", route: .mixed, embedding: fixture.basis(0), batchID: "review-a")
        try fixture.voiceprint(meetingID: second, label: "Speaker 1", route: .mixed, embedding: fixture.basis(1), batchID: "review-a")
        try fixture.suggest(meetingID: first, label: "Speaker 1", personID: ben, score: 0.7, route: .mixed, batchID: "review-a")
        // A name the operator accepted from the review stays in the batch as an applied row.
        try fixture.store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: second, route: .mixed, speakerLabel: "Speaker 1", personID: ben, score: 0.7,
                source: .voice, state: .applied, locked: false, batchID: "review-a"
            )
        )
        // A capture pass at the end of a live meeting is not a review.
        try fixture.voiceprint(meetingID: first, label: "Speaker 2", route: .system, embedding: fixture.basis(2), batchID: "capture-b")
        // Fixed times far from now, so the start can only be the earliest print of the batch: not its
        // latest one, and not the time of the read.
        fixture.execute("UPDATE meeting_speaker_voiceprints SET created_at = 1700000500 WHERE batch_id = 'review-a' AND meeting_id = \(first)")
        fixture.execute("UPDATE meeting_speaker_voiceprints SET created_at = 1700000300 WHERE batch_id = 'review-a' AND meeting_id = \(second)")

        let batches = try fixture.store.speakerReviewBatches()

        #expect(batches.map(\.batchID) == ["review-a"])
        let batch = try #require(batches.first)
        #expect(batch.meetingIDs == [first, second].sorted())
        #expect(batch.printCount == 2)
        #expect(batch.suggestedCount == 1)
        #expect(batch.appliedCount == 1)
        #expect(batch.startedAt == Date(timeIntervalSince1970: 1_700_000_300))
    }

    @Test("an audio import stores mixed prints too, so only the review id prefix marks a review")
    func importBatchIsNotListed() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting(title: "Imported")
        let review = SpeakerBackfillService.newReviewBatchID()
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", route: .mixed, embedding: fixture.basis(0), batchID: UUID().uuidString)
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", route: .mixed, embedding: fixture.basis(1), batchID: review)

        let batches = try fixture.store.speakerReviewBatches()

        // The literal, not the constant: an id minted from the constant always starts with it, so only
        // the literal catches a prefix that drifts from the one stored reviews already carry.
        #expect(review.hasPrefix("review-"))
        #expect(batches.map(\.batchID) == [review])
    }

    @Test("rejection records carry the time they were made")
    func rejectionRecords() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.store.addSpeakerRejection(meetingID: meetingID, route: .mixed, label: "Speaker 1", personID: ada)
        // A fixed time far from now, so only the stored column can produce it: not the time of the
        // read, and not any time stamped later.
        fixture.execute("UPDATE meeting_speaker_rejections SET created_at = 1700000700 WHERE meeting_id = \(meetingID)")

        let records = try fixture.store.speakerRejectionRecords(meetingID: meetingID)

        #expect(records.count == 1)
        #expect(records.first?.personID == ada)
        #expect(records.first?.route == .mixed)
        #expect(records.first?.createdAt == Date(timeIntervalSince1970: 1_700_000_700))
    }

    @Test("a batch lists its assignments with their state")
    func batchAssignments() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.suggest(meetingID: meetingID, label: "Speaker 1", personID: ben, score: 0.7, route: .mixed, batchID: "review-a")
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.7, route: .mixed, batchID: "review-z")

        let rows = try fixture.store.speakerBatchAssignments(batchID: "review-a")

        #expect(rows.map(\.speakerLabel) == ["Speaker 1"])
        #expect(rows.first?.state == .suggested)
    }
}
