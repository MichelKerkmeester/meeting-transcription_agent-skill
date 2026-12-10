// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Store
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import SQLite3

// MARK: - 2. SPEAKER VOICEPRINT
/// A captured voice vector for one speaker label of one meeting, together with
/// the person it was taught for.
public struct SpeakerVoiceprint: Sendable, Equatable {
    public var id: Int64?
    public var meetingID: Int64
    public var route: SpeakerAudioRoute
    public var speakerLabel: String
    public var speakerKey: String
    public var personID: String?
    public var confirmed: Bool
    public var embedding: [Float]
    public var modelKey: String
    public var speechSeconds: Double
    public var sampleStart: Double?
    public var sampleEnd: Double?
    public var batchID: String?
    public var createdAt: Date

    public var dimension: Int { embedding.count }

    public init(
        id: Int64? = nil,
        meetingID: Int64,
        route: SpeakerAudioRoute,
        speakerLabel: String,
        speakerKey: String,
        personID: String? = nil,
        confirmed: Bool = false,
        embedding: [Float],
        modelKey: String,
        speechSeconds: Double,
        sampleStart: Double? = nil,
        sampleEnd: Double? = nil,
        batchID: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.meetingID = meetingID
        self.route = route
        self.speakerLabel = speakerLabel
        self.speakerKey = speakerKey
        self.personID = personID
        self.confirmed = confirmed
        self.embedding = embedding
        self.modelKey = modelKey
        self.speechSeconds = speechSeconds
        self.sampleStart = sampleStart
        self.sampleEnd = sampleEnd
        self.batchID = batchID
        self.createdAt = createdAt
    }
}

// MARK: - 3. SPEAKER ASSIGNMENT
/// The name a speaker label carries in one meeting. A suggestion waits for
/// review, while an applied row renames the transcript.
public struct SpeakerAssignment: Sendable, Equatable {
    public enum Source: String, Sendable, CaseIterable {
        case user
        case voice
    }

    public enum State: String, Sendable, CaseIterable {
        case suggested
        case applied
    }

    public var meetingID: Int64
    public var route: SpeakerAudioRoute
    public var speakerLabel: String
    public var personID: String
    public var score: Float?
    public var source: Source
    public var state: State
    public var locked: Bool
    public var batchID: String?

    public init(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        speakerLabel: String,
        personID: String,
        score: Float? = nil,
        source: Source,
        state: State,
        locked: Bool = false,
        batchID: String? = nil
    ) {
        self.meetingID = meetingID
        self.route = route
        self.speakerLabel = speakerLabel
        self.personID = personID
        self.score = score
        self.source = source
        self.state = state
        self.locked = locked
        self.batchID = batchID
    }
}

/// A user's statement that a label of one meeting is not this person.
public struct SpeakerRejection: Sendable, Equatable {
    public var route: SpeakerAudioRoute
    public var speakerLabel: String
    public var personID: String

    public init(route: SpeakerAudioRoute, speakerLabel: String, personID: String) {
        self.route = route
        self.speakerLabel = speakerLabel
        self.personID = personID
    }
}

/// A confirmed name a re-transcription could not place on any new label. It holds
/// no voice data, only the person and the name to show.
public struct DroppedSpeakerName: Sendable, Equatable, Identifiable {
    public var personID: String
    public var displayName: String
    public var id: String { personID }

    public init(personID: String, displayName: String) {
        self.personID = personID
        self.displayName = displayName
    }
}

/// What a writer read about one label before it wrote: the person applied to it, or none. A write
/// that carries it fails when another writer changed the label in between, so a name the operator
/// set meanwhile is never replaced or removed without the writer knowing.
public struct SpeakerNameExpectation: Sendable, Equatable {
    public var appliedPersonID: String?
    /// When set, the applied row must also still have this source and lock, so a voice name the
    /// operator confirmed by hand in between counts as changed even though the person is the same.
    public var appliedSource: SpeakerAssignment.Source?
    public var appliedLocked: Bool?

    public init(appliedPersonID: String?, appliedSource: SpeakerAssignment.Source? = nil, appliedLocked: Bool? = nil) {
        self.appliedPersonID = appliedPersonID
        self.appliedSource = appliedSource
        self.appliedLocked = appliedLocked
    }
}

/// Posted after a write that can change the name a transcript label shows, so an open view reads again.
public enum SpeakerNameChanges {
    public static let didChange = Notification.Name("MuesliSpeakerNamesDidChange")
    public static func post() { NotificationCenter.default.post(name: didChange, object: nil) }

    /// The notice a second process (the command line) sends after it changed a name, so the running
    /// app reads again. A write in this process posts `didChange` itself and needs no relay.
    public static let crossProcessDidChange = Notification.Name("com.muesli.speakerNamesChanged")
    public static func postAcrossProcesses() {
        DistributedNotificationCenter.default().post(name: crossProcessDidChange, object: nil)
    }
}

// MARK: - 4. SPEAKER NAME TRANSACTION
/// One connection and one transaction for a caller that removes a voice sample
/// and then renames a label. The removal of the sample and the rename that
/// follows must land together or not at all, so they cannot be two separate
/// writes that a failure can tear apart.
public struct SpeakerNameTransaction {
    private let store: DictationStore
    private let db: OpaquePointer?

    fileprivate init(store: DictationStore, db: OpaquePointer?) {
        self.store = store
        self.db = db
    }

    public func deleteVoiceSample(id: Int64) throws {
        try store.deleteVoiceSample(id: id, db: db)
    }

    public func forgetVoices(personID: String) throws {
        try store.deleteVoiceRows(personID: personID, db: db)
    }

    public func meetingIDsWithAutomaticNames(personID: String) throws -> [Int64] {
        try store.meetingIDsWithAutomaticNames(personID: personID, db: db)
    }

    public func speakerVoiceprints(meetingID: Int64) throws -> [SpeakerVoiceprint] {
        try store.speakerVoiceprints(meetingID: meetingID, db: db)
    }

    public func speakerAssignments(meetingID: Int64) throws -> [SpeakerAssignment] {
        try store.speakerAssignments(meetingID: meetingID, db: db)
    }

    public func speakerRejections(meetingID: Int64) throws -> [String: Set<String>] {
        try store.speakerRejections(meetingID: meetingID, db: db)
    }

    public func personVoiceSamples(
        minimumSeconds: Double
    ) throws -> [SpeakerVoiceprintMatcher.PersonSamples] {
        try store.personVoiceSamples(minimumSeconds: minimumSeconds, db: db)
    }

    public func upsertSpeakerAssignment(_ assignment: SpeakerAssignment) throws {
        try store.writeSpeakerAssignment(assignment, db: db)
    }

    public func deleteSpeakerAssignment(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String
    ) throws {
        try store.deleteSpeakerAssignment(meetingID: meetingID, route: route, label: label, db: db)
    }
}

// MARK: - 5. SCHEMA
/// Voice prints, per-label assignments, per-label rejections and the journal
/// that lets a people merge be undone. A print is a vector blob so it can never
/// be read back through the text-only SQL helpers.
private enum SpeakerIdentitySchema {
    static let statements: [String] = [
        """
        CREATE TABLE IF NOT EXISTS meeting_speaker_voiceprints (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            meeting_id INTEGER NOT NULL REFERENCES meetings(id) ON DELETE CASCADE,
            route TEXT NOT NULL CHECK(route IN ('system','microphone','mixed')),
            speaker_label TEXT NOT NULL,
            speaker_key TEXT NOT NULL,
            person_id TEXT,
            confirmed INTEGER NOT NULL DEFAULT 0,
            embedding BLOB NOT NULL,
            dimension INTEGER NOT NULL,
            model_key TEXT NOT NULL,
            speech_seconds REAL NOT NULL,
            sample_start REAL,
            sample_end REAL,
            batch_id TEXT,
            created_at REAL NOT NULL,
            UNIQUE(meeting_id, route, speaker_label))
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_meeting_speaker_voiceprints_person
            ON meeting_speaker_voiceprints(person_id, confirmed)
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_meeting_speaker_voiceprints_batch
            ON meeting_speaker_voiceprints(batch_id)
        """,
        """
        CREATE TABLE IF NOT EXISTS meeting_speaker_assignments (
            meeting_id INTEGER NOT NULL REFERENCES meetings(id) ON DELETE CASCADE,
            route TEXT NOT NULL,
            speaker_label TEXT NOT NULL,
            person_id TEXT NOT NULL,
            score REAL,
            source TEXT NOT NULL CHECK(source IN ('user','voice')),
            state TEXT NOT NULL CHECK(state IN ('suggested','applied')),
            locked INTEGER NOT NULL DEFAULT 0,
            batch_id TEXT,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            PRIMARY KEY(meeting_id, route, speaker_label))
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_meeting_speaker_assignments_person
            ON meeting_speaker_assignments(person_id)
        """,
        """
        CREATE TABLE IF NOT EXISTS meeting_speaker_rejections (
            meeting_id INTEGER NOT NULL REFERENCES meetings(id) ON DELETE CASCADE,
            route TEXT NOT NULL,
            speaker_label TEXT NOT NULL,
            person_id TEXT NOT NULL,
            created_at REAL NOT NULL,
            PRIMARY KEY(meeting_id, route, speaker_label, person_id))
        """,
        """
        CREATE TABLE IF NOT EXISTS meeting_people_merge_speaker_rows (
            merge_id TEXT NOT NULL,
            kind TEXT NOT NULL CHECK(kind IN ('voiceprint','assignment','rejection')),
            row_key TEXT NOT NULL,
            original_person_id TEXT NOT NULL,
            PRIMARY KEY(merge_id, kind, row_key))
        """,
        """
        CREATE TABLE IF NOT EXISTS meeting_speaker_dropped_names (
            meeting_id INTEGER NOT NULL REFERENCES meetings(id) ON DELETE CASCADE,
            person_id TEXT NOT NULL,
            created_at REAL NOT NULL,
            PRIMARY KEY(meeting_id, person_id))
        """,
        """
        CREATE TABLE IF NOT EXISTS meeting_people_merge_dropped_names (
            merge_id TEXT NOT NULL,
            meeting_id INTEGER NOT NULL REFERENCES meetings(id) ON DELETE CASCADE,
            original_person_id TEXT NOT NULL,
            target_had_entry INTEGER NOT NULL,
            created_at REAL NOT NULL,
            PRIMARY KEY(merge_id, meeting_id))
        """,
    ]
}

extension DictationStore {

    /// Runs on every launch, so each statement is idempotent.
    func migrateSpeakerIdentity(db: OpaquePointer?) throws {
        for statement in SpeakerIdentitySchema.statements {
            try MeetingChatSQL.execute(statement, db: db)
        }
    }

    // MARK: - 6. VOICE PRINTS

    /// A print captured again for the same label replaces the previous one,
    /// because the fresh capture is the newer evidence for that voice. A print a
    /// user confirmed is the teaching sample its name rests on, so only another
    /// confirmed write may replace it. The row keeps its id, so a merge journal
    /// and a sample id still find it.
    @discardableResult
    public func insertSpeakerVoiceprints(_ prints: [SpeakerVoiceprint]) throws -> Int {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try writeSpeakerVoiceprints(prints, db: db)
            }
        }
    }

    /// One capture writes its prints and its names together, so a failure leaves
    /// neither.
    @discardableResult
    public func insertSpeakerCapture(prints: [SpeakerVoiceprint], assignments: [SpeakerAssignment]) throws -> Int {
        let stored = try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                let written = try writeSpeakerVoiceprints(prints, db: db)
                for assignment in assignments {
                    try writeSpeakerAssignment(assignment, db: db)
                }
                return written
            }
        }
        SpeakerNameChanges.post()
        return stored
    }

    public func speakerVoiceprints(meetingID: Int64) throws -> [SpeakerVoiceprint] {
        try withChatDatabase { db in
            try speakerVoiceprints(meetingID: meetingID, db: db)
        }
    }

    fileprivate func speakerVoiceprints(
        meetingID: Int64,
        db: OpaquePointer?
    ) throws -> [SpeakerVoiceprint] {
        try MeetingChatSQL.rows(
            """
            SELECT \(SpeakerColumns.voiceprints)
            FROM meeting_speaker_voiceprints
            WHERE meeting_id = ?
            ORDER BY route, speaker_label
            """,
            [.integer(meetingID)],
            db: db,
            map: { speakerVoiceprintRow($0) }
        )
    }

    /// Teaching samples only: a print counts once a user confirmed it for a
    /// person who still exists.
    public func personVoiceSamples(minimumSeconds: Double) throws -> [SpeakerVoiceprintMatcher.PersonSamples] {
        try withChatDatabase { db in
            try personVoiceSamples(minimumSeconds: minimumSeconds, db: db)
        }
    }

    fileprivate func personVoiceSamples(
        minimumSeconds: Double,
        db: OpaquePointer?
    ) throws -> [SpeakerVoiceprintMatcher.PersonSamples] {
        let rows = try MeetingChatSQL.rows(
            """
            SELECT v.person_id, v.embedding, v.model_key, v.speech_seconds
            FROM meeting_speaker_voiceprints v
            WHERE v.confirmed = 1
              AND v.person_id IS NOT NULL
              AND v.speech_seconds >= ?
              AND v.person_id IN (SELECT id FROM meeting_people)
            ORDER BY v.person_id, v.id
            """,
            [.real(minimumSeconds)],
            db: db
        ) { statement -> (String, SpeakerVoiceprintMatcher.PersonSamples.Sample) in
            (
                MeetingChatSQL.text(statement, 0),
                SpeakerVoiceprintMatcher.PersonSamples.Sample(
                    embedding: speakerVector(statement, column: 1),
                    modelKey: MeetingChatSQL.text(statement, 2),
                    speechSeconds: sqlite3_column_double(statement, 3)
                )
            )
        }
        var order: [String] = []
        var grouped: [String: [SpeakerVoiceprintMatcher.PersonSamples.Sample]] = [:]
        for (personID, sample) in rows {
            guard speakerHasUsableVector(sample.embedding) else { continue }
            if grouped[personID] == nil { order.append(personID) }
            grouped[personID, default: []].append(sample)
        }
        return order.map {
            SpeakerVoiceprintMatcher.PersonSamples(personID: $0, samples: grouped[$0] ?? [])
        }
    }

    /// Prints no one has been told who they belong to, most recent first.
    public func unnamedVoiceprints() throws -> [SpeakerVoiceprint] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT \(SpeakerColumns.voiceprints)
                FROM meeting_speaker_voiceprints
                WHERE person_id IS NULL
                ORDER BY created_at DESC, id DESC
                """,
                db: db,
                map: { speakerVoiceprintRow($0) }
            )
        }
    }

    public func voiceSamples(personID: String) throws -> [SpeakerVoiceprint] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT \(SpeakerColumns.voiceprints)
                FROM meeting_speaker_voiceprints
                WHERE person_id = ? AND confirmed = 1
                ORDER BY created_at DESC, id DESC
                """,
                [.text(personID)],
                db: db,
                map: { speakerVoiceprintRow($0) }
            )
        }
    }

    public func deleteVoiceSample(id: Int64) throws {
        try withChatDatabase { db in
            try deleteVoiceSample(id: id, db: db)
        }
    }

    fileprivate func deleteVoiceSample(id: Int64, db: OpaquePointer?) throws {
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_speaker_voiceprints WHERE id = ?",
            [.integer(id)],
            db: db
        )
    }

    // MARK: - 7. ASSIGNMENTS AND REJECTIONS

    /// An automatic write never changes a locked row, so a confirmed name stays
    /// until a user changes it.
    public func upsertSpeakerAssignment(_ assignment: SpeakerAssignment) throws {
        try withChatDatabase { db in
            try writeSpeakerAssignment(assignment, db: db)
        }
        SpeakerNameChanges.post()
    }

    public func speakerAssignments(meetingID: Int64) throws -> [SpeakerAssignment] {
        try withChatDatabase { db in
            try speakerAssignments(meetingID: meetingID, db: db)
        }
    }

    fileprivate func speakerAssignments(
        meetingID: Int64,
        db: OpaquePointer?
    ) throws -> [SpeakerAssignment] {
        try MeetingChatSQL.rows(
            """
            SELECT \(SpeakerColumns.assignments)
            FROM meeting_speaker_assignments
            WHERE meeting_id = ?
            ORDER BY route, speaker_label
            """,
            [.integer(meetingID)],
            db: db,
            map: { speakerAssignmentRow($0) }
        )
    }

    /// A merge undo returns every journaled key that now holds the merge target to
    /// its original person, so a name that is removed must take its journal key with
    /// it, or the undo would take a later name for the same label away again. Runs
    /// before the rows it names are deleted.
    fileprivate func pruneAssignmentJournal(
        where condition: String,
        _ values: [MeetingChatSQL.Value],
        db: OpaquePointer?
    ) throws {
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'assignment'
              AND row_key IN (
                SELECT CAST(meeting_id AS TEXT) || '|' || route || '|' || speaker_label
                FROM meeting_speaker_assignments WHERE \(condition))
            """,
            values,
            db: db
        )
    }

    public func deleteSpeakerAssignment(meetingID: Int64, route: SpeakerAudioRoute, label: String) throws {
        try withChatDatabase { db in
            // The journal key and the name go together, or a failure between them would leave a name no undo can return.
            try MeetingChatSQL.transaction(db: db) {
                try deleteSpeakerAssignment(meetingID: meetingID, route: route, label: label, db: db)
            }
        }
        SpeakerNameChanges.post()
    }

    fileprivate func deleteSpeakerAssignment(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        db: OpaquePointer?
    ) throws {
        try pruneAssignmentJournal(
            where: "meeting_id = ? AND route = ? AND speaker_label = ?",
            [.integer(meetingID), .text(route.rawValue), .text(label)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_assignments
            WHERE meeting_id = ? AND route = ? AND speaker_label = ?
            """,
            [.integer(meetingID), .text(route.rawValue), .text(label)],
            db: db
        )
    }

    /// One transaction turns several name changes into one commit, so a caller
    /// that removes a voice sample and then renames a label leaves no half-done
    /// state behind. The change notification arrives only once the commit has
    /// succeeded.
    public func speakerNameTransaction<T>(_ body: (SpeakerNameTransaction) throws -> T) throws -> T {
        let result = try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try body(SpeakerNameTransaction(store: self, db: db))
            }
        }
        SpeakerNameChanges.post()
        return result
    }

    /// Meetings where the voice matcher, not a user, named this person. Only these
    /// can lose or change a name when one of the person's samples goes away.
    public func meetingIDsWithAutomaticNames(personID: String) throws -> [Int64] {
        try withChatDatabase { db in
            try meetingIDsWithAutomaticNames(personID: personID, db: db)
        }
    }

    fileprivate func meetingIDsWithAutomaticNames(
        personID: String,
        db: OpaquePointer?
    ) throws -> [Int64] {
        try MeetingChatSQL.rows(
            """
            SELECT DISTINCT meeting_id
            FROM meeting_speaker_assignments
            WHERE person_id = ? AND locked = 0 AND source = 'voice'
            ORDER BY meeting_id
            """,
            [.text(personID)],
            db: db,
            map: { sqlite3_column_int64($0, 0) }
        )
    }

    public func addSpeakerRejection(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String
    ) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.execute(
                """
                INSERT OR IGNORE INTO meeting_speaker_rejections
                  (meeting_id, route, speaker_label, person_id, created_at)
                VALUES (?, ?, ?, ?, ?)
                """,
                [
                    .integer(meetingID),
                    .text(route.rawValue),
                    .text(label),
                    .text(personID),
                    .real(Date().timeIntervalSince1970),
                ],
                db: db
            )
        }
    }

    /// A rejection holds the matcher back only while it stands, so removing one
    /// deletes just that row and leaves prints and names alone.
    public func removeSpeakerRejection(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String
    ) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try deleteSpeakerRejection(
                    meetingID: meetingID,
                    route: route,
                    label: label,
                    personID: personID,
                    db: db
                )
            }
        }
    }

    /// A merge journals the rejections it copied to the target so its undo can take them
    /// back. Once the user removes such a copy, a later rejection of the same label is a
    /// new decision, so the journal entry goes with the copy.
    fileprivate func deleteSpeakerRejection(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        db: OpaquePointer?
    ) throws {
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_rejections
            WHERE meeting_id = ? AND route = ? AND speaker_label = ? AND person_id = ?
            """,
            [.integer(meetingID), .text(route.rawValue), .text(label), .text(personID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'rejection' AND row_key = ?
              AND merge_id IN (SELECT id FROM meeting_people_merges WHERE target_id = ?)
            """,
            [.text("\(meetingID)|\(route.rawValue)|\(label)"), .text(personID)],
            db: db
        )
    }

    public func speakerRejections(meetingID: Int64) throws -> [String: Set<String>] {
        try withChatDatabase { db in
            try speakerRejections(meetingID: meetingID, db: db)
        }
    }

    fileprivate func speakerRejections(
        meetingID: Int64,
        db: OpaquePointer?
    ) throws -> [String: Set<String>] {
        let rows = try MeetingChatSQL.rows(
            """
            SELECT speaker_label, person_id
            FROM meeting_speaker_rejections
            WHERE meeting_id = ?
            ORDER BY speaker_label, person_id
            """,
            [.integer(meetingID)],
            db: db
        ) { statement in
            (MeetingChatSQL.text(statement, 0), MeetingChatSQL.text(statement, 1))
        }
        var rejections: [String: Set<String>] = [:]
        for (label, personID) in rows {
            rejections[label, default: []].insert(personID)
        }
        return rejections
    }

    /// "Not this person" retracts that person's name on every route, records the
    /// rejection against the route the user gave, and stops the print teaching,
    /// all or nothing. With `requiringSuggestion` the write goes ahead only while
    /// that person is still suggested on the route and label, checked inside the
    /// transaction, so a name another process accepted after the caller read the
    /// suggestion is never removed, and a rejection it already made is not made twice.
    public func rejectSpeaker(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        expecting: SpeakerNameExpectation? = nil,
        requiringSuggestion: Bool = false
    ) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try requireAppliedPerson(expecting, meetingID: meetingID, label: label, db: db)
                if requiringSuggestion {
                    let suggested = try MeetingChatSQL.rows(
                        """
                        SELECT 1 FROM meeting_speaker_assignments
                        WHERE meeting_id = ? AND route = ? AND speaker_label = ? AND person_id = ? AND state = 'suggested'
                        LIMIT 1
                        """,
                        [.integer(meetingID), .text(route.rawValue), .text(label), .text(personID)],
                        db: db
                    ) { _ in true }
                    guard !suggested.isEmpty else { throw SpeakerAssignmentError.noSuggestion }
                }
                try MeetingChatSQL.execute(
                    """
                    INSERT OR IGNORE INTO meeting_speaker_rejections
                      (meeting_id, route, speaker_label, person_id, created_at)
                    VALUES (?, ?, ?, ?, ?)
                    """,
                    [
                        .integer(meetingID),
                        .text(route.rawValue),
                        .text(label),
                        .text(personID),
                        .real(Date().timeIntervalSince1970),
                    ],
                    db: db
                )
                try pruneAssignmentJournal(
                    where: "meeting_id = ? AND speaker_label = ? AND person_id = ?",
                    [.integer(meetingID), .text(label), .text(personID)],
                    db: db
                )
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_speaker_assignments
                    WHERE meeting_id = ? AND speaker_label = ? AND person_id = ?
                    """,
                    [.integer(meetingID), .text(label), .text(personID)],
                    db: db
                )
                try MeetingChatSQL.execute(
                    """
                    UPDATE meeting_speaker_voiceprints
                    SET person_id = NULL, confirmed = 0
                    WHERE meeting_id = ? AND speaker_label = ?
                      AND person_id = ? AND confirmed = 1
                    """,
                    [.integer(meetingID), .text(label), .text(personID)],
                    db: db
                )
            }
        }
        SpeakerNameChanges.post()
    }

    /// A reader resolves a name by label rather than by route, so clearing covers
    /// the whole label: its names go on every route and the label's own print
    /// stops teaching, so the next match cannot put the name back from it.
    /// With `removingPerson` the same transaction also takes back the person a typed name made when nothing
    /// else uses them, and keeps them otherwise; the clear is made either way. Returns whether that person was
    /// removed.
    @discardableResult
    public func clearSpeakerName(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        expecting: SpeakerNameExpectation? = nil,
        removingPerson: String? = nil
    ) throws -> Bool {
        let removed = try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try requireAppliedPerson(expecting, meetingID: meetingID, label: label, db: db)
                try MeetingChatSQL.execute(
                    """
                    UPDATE meeting_speaker_voiceprints
                    SET person_id = NULL, confirmed = 0
                    WHERE meeting_id = ? AND speaker_label = ? AND confirmed = 1
                    """,
                    [.integer(meetingID), .text(label)],
                    db: db
                )
                try pruneAssignmentJournal(
                    where: "meeting_id = ? AND speaker_label = ? AND (route = ? OR state = 'applied')",
                    [.integer(meetingID), .text(label), .text(route.rawValue)],
                    db: db
                )
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_speaker_assignments
                    WHERE meeting_id = ? AND speaker_label = ? AND (route = ? OR state = 'applied')
                    """,
                    [.integer(meetingID), .text(label), .text(route.rawValue)],
                    db: db
                )
                guard let removingPerson else { return false }
                return try removeTypedNamePerson(meetingID: meetingID, personID: removingPerson, db: db)
            }
        }
        SpeakerNameChanges.post()
        return removed
    }

    /// A confirmed name is a user decision, so it locks the label and becomes
    /// teaching evidence. Confirming a person also clears the rejection the
    /// user earlier recorded for that label, and any name the same label holds
    /// on another route, because a reader resolves a label without its route.
    /// Confirming a person also clears that person's unplaced-name entry for the
    /// meeting. With `requiringSuggestion` the write goes ahead only while that
    /// person is still suggested on the route and label, checked inside the
    /// transaction, so a rejection another process made after the caller read the
    /// suggestion is never reversed.
    /// With `removingPerson` the same transaction also takes back the person a typed name made when nothing
    /// else uses them, and keeps them otherwise; the name is written either way. Returns whether that person was
    /// removed.
    @discardableResult
    public func confirmSpeaker(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        batchID: String? = nil,
        expecting: SpeakerNameExpectation? = nil,
        requiringSuggestion: Bool = false,
        removingPerson: String? = nil
    ) throws -> Bool {
        let removed = try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try writeConfirmedSpeaker(
                    meetingID: meetingID,
                    route: route,
                    label: label,
                    personID: personID,
                    batchID: batchID,
                    expecting: expecting,
                    requiringSuggestion: requiringSuggestion,
                    db: db
                )
                guard let removingPerson else { return false }
                return try removeTypedNamePerson(meetingID: meetingID, personID: removingPerson, db: db)
            }
        }
        SpeakerNameChanges.post()
        return removed
    }

    /// Names a label after a new person made from a typed name, the way the meeting's people list makes one,
    /// in one transaction: a write the expectation refuses leaves no person or participant behind. The caller
    /// decided from an earlier read that nobody has the name, so the transaction checks it again, compared
    /// without case or accents, which SQLite's NOCASE does not ignore, and throws `personNameTaken` rather than
    /// make a second person with it. Returns the new person's id.
    public func confirmSpeakerAsNewPerson(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        name: String,
        expecting: SpeakerNameExpectation? = nil
    ) throws -> String {
        let personID = try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let names = try MeetingChatSQL.rows("SELECT display_name FROM meeting_people", db: db) { MeetingChatSQL.text($0, 0) }
                guard !names.contains(where: { $0.compare(wanted, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) else {
                    throw DictationStoreError.personNameTaken
                }
                let personID = try attachTypedNameParticipant(meetingID: meetingID, name: name, db: db)
                try writeConfirmedSpeaker(
                    meetingID: meetingID,
                    route: route,
                    label: label,
                    personID: personID,
                    batchID: nil,
                    expecting: expecting,
                    requiringSuggestion: false,
                    db: db
                )
                return personID
            }
        }
        SpeakerNameChanges.post()
        return personID
    }

    /// The rows a confirmed name writes, inside a transaction the caller holds.
    private func writeConfirmedSpeaker(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        batchID: String?,
        expecting: SpeakerNameExpectation?,
        requiringSuggestion: Bool,
        db: OpaquePointer?
    ) throws {
        try requireAppliedPerson(expecting, meetingID: meetingID, label: label, db: db)
        if requiringSuggestion {
            let suggested = try MeetingChatSQL.rows(
                """
                SELECT 1 FROM meeting_speaker_assignments
                WHERE meeting_id = ? AND route = ? AND speaker_label = ? AND person_id = ? AND state = 'suggested'
                LIMIT 1
                """,
                [.integer(meetingID), .text(route.rawValue), .text(label), .text(personID)],
                db: db
            ) { _ in true }
            guard !suggested.isEmpty else { throw SpeakerAssignmentError.noSuggestion }
        }
        let assignment = SpeakerAssignment(
            meetingID: meetingID,
            route: route,
            speakerLabel: label,
            personID: personID,
            score: nil,
            source: .user,
            state: .applied,
            locked: true,
            batchID: batchID
        )
        try pruneAssignmentJournal(
            where: "meeting_id = ? AND speaker_label = ? AND route <> ?",
            [.integer(meetingID), .text(label), .text(route.rawValue)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_assignments
            WHERE meeting_id = ? AND speaker_label = ? AND route <> ?
            """,
            [.integer(meetingID), .text(label), .text(route.rawValue)],
            db: db
        )
        try writeSpeakerAssignment(assignment, db: db)
        try MeetingChatSQL.execute(
            """
            UPDATE meeting_speaker_voiceprints
            SET person_id = ?, confirmed = 1
            WHERE meeting_id = ? AND route = ? AND speaker_label = ?
            """,
            [.text(personID), .integer(meetingID), .text(route.rawValue), .text(label)],
            db: db
        )
        try deleteSpeakerRejection(
            meetingID: meetingID,
            route: route,
            label: label,
            personID: personID,
            db: db
        )
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_speaker_dropped_names WHERE meeting_id = ? AND person_id = ?",
            [.integer(meetingID), .text(personID)],
            db: db
        )
        // The user's latest word on a label outranks an earlier merge, so
        // undoing that merge cannot take this name away again.
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'assignment' AND row_key = ?
            """,
            [.text("\(meetingID)|\(route.rawValue)|\(label)")],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'voiceprint'
              AND row_key IN (
                SELECT CAST(id AS TEXT) FROM meeting_speaker_voiceprints
                WHERE meeting_id = ? AND route = ? AND speaker_label = ?)
            """,
            [.integer(meetingID), .text(route.rawValue), .text(label)],
            db: db
        )
    }

    /// Names of the people a re-transcription could not place, in the order the
    /// people page shows them. A person who holds an applied name in the meeting is
    /// already shown there, so it is not listed, also after a merge moved the entry.
    public func droppedSpeakerNames(meetingID: Int64) throws -> [DroppedSpeakerName] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT d.person_id, p.display_name
                FROM meeting_speaker_dropped_names d
                JOIN meeting_people p ON p.id = d.person_id
                WHERE d.meeting_id = ?
                  AND NOT EXISTS (
                    SELECT 1 FROM meeting_speaker_assignments a
                    WHERE a.meeting_id = d.meeting_id
                      AND a.person_id = d.person_id
                      AND a.state = 'applied')
                ORDER BY p.display_name COLLATE NOCASE, d.person_id
                """,
                [.integer(meetingID)],
                db: db,
                map: { DroppedSpeakerName(personID: MeetingChatSQL.text($0, 0),
                                          displayName: MeetingChatSQL.text($0, 1)) }
            )
        }
    }

    /// Every person with an unplaced-name entry in the meeting, including people the list above hides
    /// because they hold an applied name, so a caller can tell whether a write would remove one.
    public func speakerDroppedNamePersonIDs(meetingID: Int64) throws -> Set<String> {
        try withChatDatabase { db in
            Set(try MeetingChatSQL.rows(
                "SELECT person_id FROM meeting_speaker_dropped_names WHERE meeting_id = ?",
                [.integer(meetingID)],
                db: db,
                map: { MeetingChatSQL.text($0, 0) }
            ))
        }
    }

    /// A dismissed name is the user's answer, so it stops waiting on the meeting.
    public func dismissDroppedSpeakerName(meetingID: Int64, personID: String) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.execute(
                "DELETE FROM meeting_speaker_dropped_names WHERE meeting_id = ? AND person_id = ?",
                [.integer(meetingID), .text(personID)],
                db: db
            )
        }
    }

    // MARK: - 8. PEOPLE AND NAMES

    /// Voices are personal data, so deleting a person removes every print and
    /// rejection collected for them. A name a user confirmed or locked stays,
    /// because it is the user's choice and holds no voice data. The merge journal
    /// rows that point at a removed row go too, so an undo cannot address rows
    /// that are gone.
    public func forgetVoices(personID: String) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try deleteVoiceRows(personID: personID, db: db)
            }
        }
        SpeakerNameChanges.post()
    }

    /// Runs inside the caller's transaction, so the deletes land with the rest.
    /// The journal rows that point at a row removed here are taken first, so an
    /// undo cannot address a print or a name that is gone.
    fileprivate func deleteVoiceRows(personID: String, db: OpaquePointer?) throws {
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'voiceprint'
              AND row_key IN (
                  SELECT CAST(id AS TEXT) FROM meeting_speaker_voiceprints WHERE person_id = ?)
            """,
            [.text(personID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'assignment'
              AND row_key IN (
                  SELECT CAST(meeting_id AS TEXT) || '|' || route || '|' || speaker_label
                  FROM meeting_speaker_assignments
                  WHERE person_id = ? AND locked = 0 AND source = 'voice')
            """,
            [.text(personID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE kind = 'rejection'
              AND merge_id IN (SELECT id FROM meeting_people_merges WHERE target_id = ?)
            """,
            [.text(personID)],
            db: db
        )
        for table in ["meeting_speaker_voiceprints", "meeting_speaker_rejections"] {
            try MeetingChatSQL.execute(
                "DELETE FROM \(table) WHERE person_id = ?",
                [.text(personID)],
                db: db
            )
        }
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_assignments
            WHERE person_id = ? AND locked = 0 AND source = 'voice'
            """,
            [.text(personID)],
            db: db
        )
    }

    public func peopleWithVoices() throws -> [(
        personID: String,
        displayName: String,
        sampleCount: Int,
        lastHeardAt: Date
    )] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT v.person_id, p.display_name, COUNT(*),
                       MAX(CAST(COALESCE(strftime('%s', m.start_time), v.created_at) AS REAL))
                FROM meeting_speaker_voiceprints v
                JOIN meeting_people p ON p.id = v.person_id
                LEFT JOIN meetings m ON m.id = v.meeting_id
                WHERE v.confirmed = 1 AND v.person_id IS NOT NULL
                GROUP BY v.person_id, p.display_name
                ORDER BY p.display_name COLLATE NOCASE, v.person_id
                """,
                db: db
            ) { statement -> (personID: String, displayName: String, sampleCount: Int, lastHeardAt: Date) in
                (
                    personID: MeetingChatSQL.text(statement, 0),
                    displayName: MeetingChatSQL.text(statement, 1),
                    sampleCount: Int(sqlite3_column_int64(statement, 2)),
                    lastHeardAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 3))
                )
            }
        }
    }

    /// A suggested name is not shown in the transcript, so only applied rows
    /// resolve. When one label holds an applied name on two routes, the most
    /// recent decision wins.
    public func speakerDisplayNames(meetingID: Int64) throws -> [String: String] {
        try withChatDatabase { db in
            let rows = try MeetingChatSQL.rows(
                """
                SELECT a.speaker_label, p.display_name
                FROM meeting_speaker_assignments a
                JOIN meeting_people p ON p.id = a.person_id
                WHERE a.meeting_id = ? AND a.state = 'applied'
                ORDER BY a.speaker_label, a.updated_at DESC, p.display_name
                """,
                [.integer(meetingID)],
                db: db
            ) { statement in
                (MeetingChatSQL.text(statement, 0), MeetingChatSQL.text(statement, 1))
            }
            var names: [String: String] = [:]
            for (label, displayName) in rows where names[label] == nil {
                names[label] = displayName
            }
            return names
        }
    }

    // MARK: - 9. MEETING LIFECYCLE AND MERGES

    /// Runs inside the caller's connection and transaction, so no begin or
    /// commit happens here.
    func deleteSpeakerRows(meetingID: Int64, db: OpaquePointer?) throws {
        // The journal addresses prints by id, so it goes before the prints do.
        let prefix = "\(meetingID)|"
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_people_merge_speaker_rows
            WHERE (kind = 'voiceprint' AND row_key IN (SELECT CAST(id AS TEXT) FROM meeting_speaker_voiceprints WHERE meeting_id = ?))
               OR (kind <> 'voiceprint' AND substr(row_key, 1, ?) = ?)
            """,
            [.integer(meetingID), .integer(Int64(prefix.count)), .text(prefix)],
            db: db
        )
        for table in SpeakerTables.meetingOwned {
            try MeetingChatSQL.execute(
                "DELETE FROM \(table) WHERE meeting_id = ?",
                [.integer(meetingID)],
                db: db
            )
        }
    }

    func clearSpeakerRows(db: OpaquePointer?) throws {
        for table in SpeakerTables.all {
            try MeetingChatSQL.execute("DELETE FROM \(table)", db: db)
        }
    }

    /// One capture pass owns one batch, so discarding that pass discards its
    /// prints and the names it assigned.
    /// The rows of one batch and the rejections named with it go together or not at all.
    public func deleteSpeakerRows(
        batchID: String,
        removing rejections: [(meetingID: Int64, rejection: SpeakerRejection)] = []
    ) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                for (meetingID, rejection) in rejections {
                    try deleteSpeakerRejection(
                        meetingID: meetingID,
                        route: rejection.route,
                        label: rejection.speakerLabel,
                        personID: rejection.personID,
                        db: db
                    )
                }
                try pruneAssignmentJournal(where: "batch_id = ?", [.text(batchID)], db: db)
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_people_merge_speaker_rows
                    WHERE kind = 'voiceprint'
                      AND row_key IN (SELECT CAST(id AS TEXT) FROM meeting_speaker_voiceprints WHERE batch_id = ?)
                    """,
                    [.text(batchID)],
                    db: db
                )
                try MeetingChatSQL.execute(
                    "DELETE FROM meeting_speaker_voiceprints WHERE batch_id = ?",
                    [.text(batchID)],
                    db: db
                )
                try MeetingChatSQL.execute(
                    "DELETE FROM meeting_speaker_assignments WHERE batch_id = ?",
                    [.text(batchID)],
                    db: db
                )
            }
        }
        SpeakerNameChanges.post()
    }

    /// Re-transcription can renumber labels, so a meeting's prints, names and rejections are
    /// replaced together or not at all. Unplaced names are recorded with the rows, and merge
    /// journal keys move to the new rows so an earlier merge can still be undone.
    public func replaceSpeakerRows(meetingID: Int64, prints: [SpeakerVoiceprint],
                                   assignments: [SpeakerAssignment], rejections: [SpeakerRejection],
                                   droppedPersonIDs: [String] = [],
                                   labelSuccessors: [String: String] = [:]) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                let journal = try takeSpeakerJournal(meetingID: meetingID, db: db)
                for table in SpeakerTables.identified {
                    try MeetingChatSQL.execute(
                        "DELETE FROM \(table) WHERE meeting_id = ?",
                        [.integer(meetingID)],
                        db: db
                    )
                }
                for voiceprint in prints where voiceprint.meetingID == meetingID && speakerHasUsableVector(voiceprint.embedding) {
                    try writeSpeakerVoiceprint(voiceprint, db: db)
                }
                for assignment in assignments where assignment.meetingID == meetingID {
                    try writeSpeakerAssignment(assignment, db: db)
                }
                let createdAt = Date().timeIntervalSince1970
                for rejection in rejections {
                    try MeetingChatSQL.execute(
                        """
                        INSERT OR IGNORE INTO meeting_speaker_rejections
                          (meeting_id, route, speaker_label, person_id, created_at)
                        VALUES (?, ?, ?, ?, ?)
                        """,
                        [
                            .integer(meetingID),
                            .text(rejection.route.rawValue),
                            .text(rejection.speakerLabel),
                            .text(rejection.personID),
                            .real(createdAt),
                        ],
                        db: db
                    )
                }
                for personID in droppedPersonIDs {
                    try MeetingChatSQL.execute(
                        """
                        INSERT OR IGNORE INTO meeting_speaker_dropped_names
                          (meeting_id, person_id, created_at)
                        VALUES (?, ?, ?)
                        """,
                        [.integer(meetingID), .text(personID), .real(createdAt)],
                        db: db
                    )
                }
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_speaker_dropped_names
                    WHERE meeting_id = ?
                      AND person_id IN (SELECT person_id FROM meeting_speaker_assignments WHERE meeting_id = ?)
                    """,
                    [.integer(meetingID), .integer(meetingID)],
                    db: db
                )
                try restoreSpeakerJournal(journal, meetingID: meetingID,
                                          labelSuccessors: labelSuccessors, db: db)
            }
        }
        SpeakerNameChanges.post()
    }

    /// Lifts the meeting's journal rows out before its rows are replaced, so the
    /// journal can be rewritten against the labels the fresh pass produced.
    private func takeSpeakerJournal(meetingID: Int64, db: OpaquePointer?) throws -> SpeakerJournalSnapshot {
        var printLabels: [String: String] = [:]
        let old = try MeetingChatSQL.rows(
            "SELECT CAST(id AS TEXT), speaker_label FROM meeting_speaker_voiceprints WHERE meeting_id = ?",
            [.integer(meetingID)],
            db: db,
            map: { (MeetingChatSQL.text($0, 0), MeetingChatSQL.text($0, 1)) }
        )
        for (id, label) in old { printLabels[id] = label }
        let prefix = "\(meetingID)|"
        let filter = """
            (kind = 'voiceprint' AND row_key IN (SELECT CAST(id AS TEXT) FROM meeting_speaker_voiceprints WHERE meeting_id = ?))
            OR (kind <> 'voiceprint' AND substr(row_key, 1, ?) = ?)
            """
        let values: [MeetingChatSQL.Value] = [.integer(meetingID), .integer(Int64(prefix.count)), .text(prefix)]
        let rows = try MeetingChatSQL.rows(
            "SELECT merge_id, kind, row_key, original_person_id FROM meeting_people_merge_speaker_rows WHERE \(filter)",
            values,
            db: db,
            map: {
                SpeakerJournalRow(mergeID: MeetingChatSQL.text($0, 0), kind: MeetingChatSQL.text($0, 1),
                                  rowKey: MeetingChatSQL.text($0, 2), originalPersonID: MeetingChatSQL.text($0, 3))
            }
        )
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_people_merge_speaker_rows WHERE \(filter)",
            values,
            db: db
        )
        return SpeakerJournalSnapshot(rows: rows, printLabels: printLabels)
    }

    /// A journal row follows its label's successor, so undoing an earlier merge still
    /// finds the person's new rows. A row with no successor, and every rejection row,
    /// is dropped, so a stale key never flips a new voice that reuses the label.
    private func restoreSpeakerJournal(_ journal: SpeakerJournalSnapshot, meetingID: Int64,
                                       labelSuccessors: [String: String], db: OpaquePointer?) throws {
        guard !journal.rows.isEmpty else { return }
        // Label to its new print id, first by id, so a moved row follows its label.
        var newPrintIDs: [String: String] = [:]
        let prints = try MeetingChatSQL.rows(
            "SELECT CAST(id AS TEXT), speaker_label FROM meeting_speaker_voiceprints WHERE meeting_id = ? ORDER BY id",
            [.integer(meetingID)],
            db: db,
            map: { (MeetingChatSQL.text($0, 0), MeetingChatSQL.text($0, 1)) }
        )
        for (id, label) in prints where newPrintIDs[label] == nil { newPrintIDs[label] = id }
        // Label to the route of its new assignment, first by route.
        var newRoutes: [String: String] = [:]
        let routes = try MeetingChatSQL.rows(
            "SELECT speaker_label, route FROM meeting_speaker_assignments WHERE meeting_id = ? ORDER BY route",
            [.integer(meetingID)],
            db: db,
            map: { (MeetingChatSQL.text($0, 0), MeetingChatSQL.text($0, 1)) }
        )
        for (label, route) in routes where newRoutes[label] == nil { newRoutes[label] = route }
        for row in journal.rows {
            let newKey: String
            switch row.kind {
            case "voiceprint":
                guard let oldLabel = journal.printLabels[row.rowKey], let newLabel = labelSuccessors[oldLabel],
                      let id = newPrintIDs[newLabel] else { continue }
                newKey = id
            case "assignment":
                let parts = row.rowKey.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
                guard parts.count == 3, let newLabel = labelSuccessors[String(parts[2])],
                      let route = newRoutes[newLabel] else { continue }
                newKey = "\(meetingID)|\(route)|\(newLabel)"
            default:
                continue
            }
            try MeetingChatSQL.execute(
                """
                INSERT OR IGNORE INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id)
                VALUES (?, ?, ?, ?)
                """,
                [.text(row.mergeID), .text(row.kind), .text(newKey), .text(row.originalPersonID)],
                db: db
            )
        }
    }

    /// Removes the names of one meeting and keeps its prints and its rejections,
    /// because each rejection is about a print that stays and a later match must
    /// still respect it. A name the user confirmed is not lost silently: it is
    /// listed as not matched, so the reader can place it again.
    public func clearSpeakerNames(meetingID: Int64) throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try MeetingChatSQL.execute(
                    """
                    INSERT OR IGNORE INTO meeting_speaker_dropped_names
                      (meeting_id, person_id, created_at)
                    SELECT DISTINCT meeting_id, person_id, ?
                    FROM meeting_speaker_assignments
                    WHERE meeting_id = ? AND locked = 1
                    """,
                    [.real(Date().timeIntervalSince1970), .integer(meetingID)],
                    db: db
                )
                try pruneAssignmentJournal(where: "meeting_id = ?", [.integer(meetingID)], db: db)
                try MeetingChatSQL.execute(
                    "DELETE FROM meeting_speaker_assignments WHERE meeting_id = ?",
                    [.integer(meetingID)],
                    db: db
                )
            }
        }
        SpeakerNameChanges.post()
    }

    /// Voices are personal data, so forgetting them removes every print, every
    /// rejection, the names chosen automatically and every merge journal row that
    /// points at those names. A name a user confirmed keeps its journal row, so
    /// undoing an older merge still returns that name to the person it was
    /// confirmed for.
    public func forgetAllVoices() throws {
        try withChatDatabase { db in
            try MeetingChatSQL.transaction(db: db) {
                try MeetingChatSQL.execute("DELETE FROM meeting_speaker_voiceprints", db: db)
                try MeetingChatSQL.execute("DELETE FROM meeting_speaker_rejections", db: db)
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_speaker_assignments
                    WHERE locked = 0 AND source = 'voice'
                    """,
                    db: db
                )
                try MeetingChatSQL.execute(
                    """
                    DELETE FROM meeting_people_merge_speaker_rows
                    WHERE kind <> 'assignment'
                       OR row_key NOT IN (
                           SELECT CAST(meeting_id AS TEXT) || '|' || route || '|' || speaker_label
                           FROM meeting_speaker_assignments
                       )
                    """,
                    db: db
                )
            }
        }
        SpeakerNameChanges.post()
    }

    /// Rejections are copied rather than moved because the merge may be undone,
    /// and a rejection the target already holds must not be journaled.
    func moveSpeakerRows(mergeID: String, sourceID: String, targetID: String, db: OpaquePointer?) throws {
        try MeetingChatSQL.execute(
            """
            INSERT INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id)
            SELECT ?, 'voiceprint', CAST(id AS TEXT), person_id
            FROM meeting_speaker_voiceprints WHERE person_id = ?
            """,
            [.text(mergeID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "UPDATE meeting_speaker_voiceprints SET person_id = ? WHERE person_id = ?",
            [.text(targetID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            INSERT INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id)
            SELECT ?, 'assignment', CAST(meeting_id AS TEXT) || '|' || route || '|' || speaker_label, person_id
            FROM meeting_speaker_assignments WHERE person_id = ?
            """,
            [.text(mergeID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "UPDATE meeting_speaker_assignments SET person_id = ? WHERE person_id = ?",
            [.text(targetID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            INSERT INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id)
            SELECT ?, 'rejection', CAST(s.meeting_id AS TEXT) || '|' || s.route || '|' || s.speaker_label, ?
            FROM meeting_speaker_rejections s
            WHERE s.person_id = ?
              AND NOT EXISTS (
                SELECT 1 FROM meeting_speaker_rejections t
                WHERE t.person_id = ?
                  AND t.meeting_id = s.meeting_id
                  AND t.route = s.route
                  AND t.speaker_label = s.speaker_label)
            """,
            [.text(mergeID), .text(sourceID), .text(sourceID), .text(targetID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            INSERT OR IGNORE INTO meeting_speaker_rejections
              (meeting_id, route, speaker_label, person_id, created_at)
            SELECT s.meeting_id, s.route, s.speaker_label, ?, s.created_at
            FROM meeting_speaker_rejections s
            JOIN meeting_people_merge_speaker_rows j
              ON j.merge_id = ? AND j.kind = 'rejection'
             AND j.row_key = CAST(s.meeting_id AS TEXT) || '|' || s.route || '|' || s.speaker_label
            WHERE s.person_id = ?
            """,
            [.text(targetID), .text(mergeID), .text(sourceID)],
            db: db
        )
        // The undo needs to know which entries moved and whether the target held
        // an entry of its own, because an entry the target had is not the source's
        // to take back.
        try MeetingChatSQL.execute(
            """
            INSERT INTO meeting_people_merge_dropped_names
              (merge_id, meeting_id, original_person_id, target_had_entry, created_at)
            SELECT ?, s.meeting_id, s.person_id,
                   EXISTS (
                     SELECT 1 FROM meeting_speaker_dropped_names t
                     WHERE t.meeting_id = s.meeting_id AND t.person_id = ?),
                   s.created_at
            FROM meeting_speaker_dropped_names s WHERE s.person_id = ?
            """,
            [.text(mergeID), .text(targetID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "UPDATE OR IGNORE meeting_speaker_dropped_names SET person_id = ? WHERE person_id = ?",
            [.text(targetID), .text(sourceID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_speaker_dropped_names WHERE person_id = ?",
            [.text(sourceID)],
            db: db
        )
    }

    func restoreSpeakerRows(mergeID: String, db: OpaquePointer?) throws {
        guard let targetID = try MeetingChatSQL.rows(
            "SELECT target_id FROM meeting_people_merges WHERE id = ?",
            [.text(mergeID)],
            db: db,
            map: { MeetingChatSQL.text($0, 0) }
        ).first else {
            throw NSError(
                domain: "SpeakerIdentityStore",
                code: 0,
                userInfo: [NSLocalizedDescriptionKey: "The speaker rows of this merge are incomplete."]
            )
        }
        try MeetingChatSQL.execute(
            """
            UPDATE meeting_speaker_voiceprints SET person_id = (
                SELECT j.original_person_id FROM meeting_people_merge_speaker_rows j
                WHERE j.merge_id = ? AND j.kind = 'voiceprint'
                  AND j.row_key = CAST(meeting_speaker_voiceprints.id AS TEXT))
            WHERE person_id = ?
              AND EXISTS (
                SELECT 1 FROM meeting_people_merge_speaker_rows j
                WHERE j.merge_id = ? AND j.kind = 'voiceprint'
                  AND j.row_key = CAST(meeting_speaker_voiceprints.id AS TEXT))
            """,
            [.text(mergeID), .text(targetID), .text(mergeID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            UPDATE meeting_speaker_assignments SET person_id = (
                SELECT j.original_person_id FROM meeting_people_merge_speaker_rows j
                WHERE j.merge_id = ? AND j.kind = 'assignment'
                  AND j.row_key = CAST(meeting_speaker_assignments.meeting_id AS TEXT)
                    || '|' || meeting_speaker_assignments.route
                    || '|' || meeting_speaker_assignments.speaker_label)
            WHERE person_id = ?
              AND EXISTS (
                SELECT 1 FROM meeting_people_merge_speaker_rows j
                WHERE j.merge_id = ? AND j.kind = 'assignment'
                  AND j.row_key = CAST(meeting_speaker_assignments.meeting_id AS TEXT)
                    || '|' || meeting_speaker_assignments.route
                    || '|' || meeting_speaker_assignments.speaker_label)
            """,
            [.text(mergeID), .text(targetID), .text(mergeID)],
            db: db
        )
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_rejections
            WHERE person_id = ?
              AND EXISTS (
                SELECT 1 FROM meeting_people_merge_speaker_rows j
                WHERE j.merge_id = ? AND j.kind = 'rejection'
                  AND j.row_key = CAST(meeting_speaker_rejections.meeting_id AS TEXT)
                    || '|' || meeting_speaker_rejections.route
                    || '|' || meeting_speaker_rejections.speaker_label)
            """,
            [.text(targetID), .text(mergeID)],
            db: db
        )
        // A moved entry that was dismissed or confirmed stays gone. Where the target
        // had its own entry the source's was folded into it, so the source gets
        // it back whatever happened to the target's since.
        try MeetingChatSQL.execute(
            """
            INSERT OR IGNORE INTO meeting_speaker_dropped_names (meeting_id, person_id, created_at)
            SELECT j.meeting_id, j.original_person_id, j.created_at
            FROM meeting_people_merge_dropped_names j
            WHERE j.merge_id = ?
              AND (j.target_had_entry = 1 OR EXISTS (
                SELECT 1 FROM meeting_speaker_dropped_names t
                WHERE t.meeting_id = j.meeting_id AND t.person_id = ?))
            """,
            [.text(mergeID), .text(targetID)],
            db: db
        )
        // Only the row the merge itself moved is removed, so an entry the target
        // gained after the merge, with a later timestamp, survives the undo.
        try MeetingChatSQL.execute(
            """
            DELETE FROM meeting_speaker_dropped_names
            WHERE person_id = ?
              AND EXISTS (
                SELECT 1 FROM meeting_people_merge_dropped_names j
                WHERE j.merge_id = ? AND j.target_had_entry = 0
                  AND j.meeting_id = meeting_speaker_dropped_names.meeting_id
                  AND j.created_at = meeting_speaker_dropped_names.created_at)
            """,
            [.text(targetID), .text(mergeID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_people_merge_dropped_names WHERE merge_id = ?",
            [.text(mergeID)],
            db: db
        )
        try MeetingChatSQL.execute(
            "DELETE FROM meeting_people_merge_speaker_rows WHERE merge_id = ?",
            [.text(mergeID)],
            db: db
        )
    }

    // MARK: - 10. SQL HELPERS

    private func speakerVoiceprintRow(_ statement: OpaquePointer?) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            id: sqlite3_column_int64(statement, 0),
            meetingID: sqlite3_column_int64(statement, 1),
            route: SpeakerAudioRoute(rawValue: MeetingChatSQL.text(statement, 2)) ?? .mixed,
            speakerLabel: MeetingChatSQL.text(statement, 3),
            speakerKey: MeetingChatSQL.text(statement, 4),
            personID: speakerOptionalText(statement, 5),
            confirmed: sqlite3_column_int(statement, 6) != 0,
            embedding: speakerVector(statement, column: 7),
            modelKey: MeetingChatSQL.text(statement, 9),
            speechSeconds: sqlite3_column_double(statement, 10),
            sampleStart: speakerOptionalDouble(statement, 11),
            sampleEnd: speakerOptionalDouble(statement, 12),
            batchID: speakerOptionalText(statement, 13),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 14))
        )
    }

    private func speakerAssignmentRow(_ statement: OpaquePointer?) -> SpeakerAssignment {
        SpeakerAssignment(
            meetingID: sqlite3_column_int64(statement, 0),
            route: SpeakerAudioRoute(rawValue: MeetingChatSQL.text(statement, 1)) ?? .mixed,
            speakerLabel: MeetingChatSQL.text(statement, 2),
            personID: MeetingChatSQL.text(statement, 3),
            score: speakerOptionalScore(statement, 4),
            source: SpeakerAssignment.Source(rawValue: MeetingChatSQL.text(statement, 5)) ?? .voice,
            state: SpeakerAssignment.State(rawValue: MeetingChatSQL.text(statement, 6)) ?? .suggested,
            locked: sqlite3_column_int(statement, 7) != 0,
            batchID: speakerOptionalText(statement, 8)
        )
    }

    /// Usable prints only, on the caller's transaction, so a capture commits as one unit.
    private func writeSpeakerVoiceprints(_ prints: [SpeakerVoiceprint], db: OpaquePointer?) throws -> Int {
        let usable = prints.filter { speakerHasUsableVector($0.embedding) }
        guard !usable.isEmpty else { return 0 }
        var written = 0
        for voiceprint in usable {
            try writeSpeakerVoiceprint(voiceprint, db: db)
            // A refused overwrite of a confirmed print changes no row.
            written += Int(sqlite3_changes(db))
        }
        return written
    }

    private func writeSpeakerVoiceprint(_ voiceprint: SpeakerVoiceprint, db: OpaquePointer?) throws {
        try writeSpeakerRow(
            """
            INSERT INTO meeting_speaker_voiceprints
              (meeting_id, route, speaker_label, speaker_key, person_id, confirmed, embedding, dimension,
               model_key, speech_seconds, sample_start, sample_end, batch_id, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(meeting_id, route, speaker_label) DO UPDATE SET
              speaker_key = excluded.speaker_key,
              person_id = excluded.person_id,
              confirmed = excluded.confirmed,
              embedding = excluded.embedding,
              dimension = excluded.dimension,
              model_key = excluded.model_key,
              speech_seconds = excluded.speech_seconds,
              sample_start = excluded.sample_start,
              sample_end = excluded.sample_end,
              batch_id = excluded.batch_id,
              created_at = excluded.created_at
            WHERE meeting_speaker_voiceprints.confirmed = 0 OR excluded.confirmed = 1
            """,
            [
                .integer(voiceprint.meetingID),
                .text(voiceprint.route.rawValue),
                .text(voiceprint.speakerLabel),
                .text(voiceprint.speakerKey),
                speakerTextValue(voiceprint.personID),
                .integer(voiceprint.confirmed ? 1 : 0),
                .blob(voiceprint.embedding),
                .integer(Int64(voiceprint.embedding.count)),
                .text(voiceprint.modelKey),
                .real(voiceprint.speechSeconds),
                speakerRealValue(voiceprint.sampleStart),
                speakerRealValue(voiceprint.sampleEnd),
                speakerTextValue(voiceprint.batchID),
                .real(voiceprint.createdAt.timeIntervalSince1970),
            ],
            db: db
        )
    }

    fileprivate func writeSpeakerAssignment(_ assignment: SpeakerAssignment, db: OpaquePointer?) throws {
        let now = Date().timeIntervalSince1970
        try writeSpeakerRow(
            """
            INSERT INTO meeting_speaker_assignments
              (meeting_id, route, speaker_label, person_id, score, source, state, locked, batch_id,
               created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(meeting_id, route, speaker_label) DO UPDATE SET
              person_id = excluded.person_id,
              score = excluded.score,
              source = excluded.source,
              state = excluded.state,
              locked = excluded.locked,
              batch_id = excluded.batch_id,
              updated_at = excluded.updated_at
            WHERE meeting_speaker_assignments.locked = 0 OR excluded.source = 'user'
            """,
            [
                .integer(assignment.meetingID),
                .text(assignment.route.rawValue),
                .text(assignment.speakerLabel),
                .text(assignment.personID),
                speakerScoreValue(assignment.score),
                .text(assignment.source.rawValue),
                .text(assignment.state.rawValue),
                .integer(assignment.locked ? 1 : 0),
                speakerTextValue(assignment.batchID),
                .real(now),
                .real(now),
            ],
            db: db
        )
    }

    /// The only statement path that can bind a vector blob. Everything else
    /// goes through MeetingChatSQL.
    private func writeSpeakerRow(_ sql: String, _ values: [SpeakerSQLValue], db: OpaquePointer?) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw speakerFailure(db)
        }
        defer { sqlite3_finalize(statement) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case .text(let text):
                sqlite3_bind_text(statement, index, text, -1, transient)
            case .integer(let integer):
                sqlite3_bind_int64(statement, index, integer)
            case .real(let real):
                sqlite3_bind_double(statement, index, real)
            case .null:
                sqlite3_bind_null(statement, index)
            case .blob(let embedding):
                let data = embedding.withUnsafeBufferPointer { Data(buffer: $0) }
                _ = data.withUnsafeBytes {
                    sqlite3_bind_blob(statement, index, $0.baseAddress, Int32(data.count), transient)
                }
            }
        }
        guard sqlite3_step(statement) == SQLITE_DONE else { throw speakerFailure(db) }
    }

    private func speakerFailure(_ db: OpaquePointer?) -> NSError {
        let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "The speaker database is not open."
        return NSError(
            domain: "SpeakerIdentityStore",
            code: Int(sqlite3_errcode(db)),
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

    /// Copies the stored bytes into a new array so no SQLite pointer outlives
    /// the step, and so the copy does not depend on blob alignment.
    private func speakerVector(_ statement: OpaquePointer?, column: Int32) -> [Float] {
        let byteCount = Int(sqlite3_column_bytes(statement, column))
        let stride = MemoryLayout<Float>.stride
        guard byteCount > 0, byteCount % stride == 0,
              let bytes = sqlite3_column_blob(statement, column) else { return [] }
        var values = [Float](repeating: 0, count: byteCount / stride)
        values.withUnsafeMutableBytes { destination in
            destination.copyMemory(from: UnsafeRawBufferPointer(start: bytes, count: byteCount))
        }
        return values
    }

    private func speakerHasUsableVector(_ embedding: [Float]) -> Bool {
        guard !embedding.isEmpty else { return false }
        var sumOfSquares = 0.0
        for value in embedding {
            guard value.isFinite else { return false }
            let scaled = Double(value)
            sumOfSquares += scaled * scaled
        }
        return sumOfSquares > 0 && sumOfSquares.isFinite
    }

    private func speakerOptionalText(_ statement: OpaquePointer?, _ column: Int32) -> String? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        return MeetingChatSQL.text(statement, column)
    }

    private func speakerOptionalDouble(_ statement: OpaquePointer?, _ column: Int32) -> Double? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(statement, column)
    }

    private func speakerOptionalScore(_ statement: OpaquePointer?, _ column: Int32) -> Float? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else { return nil }
        return Float(sqlite3_column_double(statement, column))
    }

    private func speakerTextValue(_ value: String?) -> SpeakerSQLValue {
        guard let value else { return .null }
        return .text(value)
    }

    private func speakerRealValue(_ value: Double?) -> SpeakerSQLValue {
        guard let value else { return .null }
        return .real(value)
    }

    private func speakerScoreValue(_ value: Float?) -> SpeakerSQLValue {
        guard let value else { return .null }
        return .real(Double(value))
    }
}

/// Column order shared by the row readers.
private enum SpeakerColumns {
    static let voiceprints = [
        "id", "meeting_id", "route", "speaker_label", "speaker_key", "person_id", "confirmed",
        "embedding", "dimension", "model_key", "speech_seconds", "sample_start", "sample_end",
        "batch_id", "created_at",
    ].joined(separator: ", ")

    static let assignments = [
        "meeting_id", "route", "speaker_label", "person_id", "score", "source", "state",
        "locked", "batch_id",
    ].joined(separator: ", ")
}

// MARK: - 11. REVIEW READS
/// A review of older meetings as the store holds it: one batch id shared by the prints
/// the pass stored for the mixed route of a kept recording.
public struct SpeakerReviewBatch: Sendable, Equatable {
    public var batchID: String
    public var meetingIDs: [Int64]
    public var startedAt: Date
    public var printCount: Int
    public var suggestedCount: Int
    public var appliedCount: Int

    public init(batchID: String, meetingIDs: [Int64], startedAt: Date, printCount: Int, suggestedCount: Int, appliedCount: Int) {
        self.batchID = batchID
        self.meetingIDs = meetingIDs
        self.startedAt = startedAt
        self.printCount = printCount
        self.suggestedCount = suggestedCount
        self.appliedCount = appliedCount
    }
}

/// One stored rejection with the time it was made. The row has no batch id, so the time is the
/// only way to tell a rejection recorded during a review from an older one.
public struct SpeakerRejectionRecord: Sendable, Equatable {
    public var route: SpeakerAudioRoute
    public var speakerLabel: String
    public var personID: String
    public var createdAt: Date

    public init(route: SpeakerAudioRoute, speakerLabel: String, personID: String, createdAt: Date) {
        self.route = route
        self.speakerLabel = speakerLabel
        self.personID = personID
        self.createdAt = createdAt
    }
}

extension DictationStore {
    /// Batches whose id carries the review prefix and whose every print is on the mixed route,
    /// which is what a review of a kept recording stores. An audio import also stores mixed
    /// prints under a batch id, so the id prefix is what marks a review. A capture pass at the
    /// end of a live meeting stores system or microphone prints. Neither appears here, so
    /// neither can be undone as a review.
    public func speakerReviewBatches() throws -> [SpeakerReviewBatch] {
        try withChatDatabase { db in
            let batches = try MeetingChatSQL.rows(
                """
                SELECT batch_id, MIN(created_at), COUNT(*)
                FROM meeting_speaker_voiceprints
                WHERE batch_id IS NOT NULL AND substr(batch_id, 1, ?) = ?
                GROUP BY batch_id
                HAVING SUM(CASE WHEN route <> 'mixed' THEN 1 ELSE 0 END) = 0
                ORDER BY MIN(created_at) DESC, batch_id
                """,
                [
                    .integer(Int64(SpeakerBackfillService.reviewBatchPrefix.count)),
                    .text(SpeakerBackfillService.reviewBatchPrefix),
                ],
                db: db
            ) { statement in
                (
                    id: MeetingChatSQL.text(statement, 0),
                    started: sqlite3_column_double(statement, 1),
                    prints: Int(sqlite3_column_int64(statement, 2))
                )
            }
            return try batches.map { batch in
                let meetings = try MeetingChatSQL.rows(
                    "SELECT DISTINCT meeting_id FROM meeting_speaker_voiceprints WHERE batch_id = ? ORDER BY meeting_id",
                    [.text(batch.id)],
                    db: db
                ) { sqlite3_column_int64($0, 0) }
                let counts = try MeetingChatSQL.rows(
                    "SELECT state, COUNT(*) FROM meeting_speaker_assignments WHERE batch_id = ? GROUP BY state",
                    [.text(batch.id)],
                    db: db
                ) { (MeetingChatSQL.text($0, 0), Int(sqlite3_column_int64($0, 1))) }
                let byState = Dictionary(uniqueKeysWithValues: counts)
                return SpeakerReviewBatch(
                    batchID: batch.id,
                    meetingIDs: meetings,
                    startedAt: Date(timeIntervalSince1970: batch.started),
                    printCount: batch.prints,
                    suggestedCount: byState["suggested"] ?? 0,
                    appliedCount: byState["applied"] ?? 0
                )
            }
        }
    }

    public func speakerBatchAssignments(batchID: String) throws -> [SpeakerAssignment] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT \(SpeakerColumns.assignments)
                FROM meeting_speaker_assignments
                WHERE batch_id = ?
                ORDER BY meeting_id, route, speaker_label
                """,
                [.text(batchID)],
                db: db,
                map: { speakerAssignmentRow($0) }
            )
        }
    }

    public func speakerRejectionRecords(meetingID: Int64) throws -> [SpeakerRejectionRecord] {
        try withChatDatabase { db in
            try MeetingChatSQL.rows(
                """
                SELECT route, speaker_label, person_id, created_at
                FROM meeting_speaker_rejections
                WHERE meeting_id = ?
                ORDER BY speaker_label, person_id
                """,
                [.integer(meetingID)],
                db: db
            ) { statement in
                SpeakerRejectionRecord(
                    route: SpeakerAudioRoute(rawValue: MeetingChatSQL.text(statement, 0)) ?? .mixed,
                    speakerLabel: MeetingChatSQL.text(statement, 1),
                    personID: MeetingChatSQL.text(statement, 2),
                    createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 3))
                )
            }
        }
    }

    /// Every known person's display name by id, for output that names a person.
    public func personDisplayNames() throws -> [String: String] {
        try withChatDatabase { db in
            let rows = try MeetingChatSQL.rows("SELECT id, display_name FROM meeting_people", db: db) {
                (MeetingChatSQL.text($0, 0), MeetingChatSQL.text($0, 1))
            }
            return Dictionary(rows, uniquingKeysWith: { first, _ in first })
        }
    }
}

/// Tables that hold identity rows. The journal is internal bookkeeping and is
/// cleared with everything else.
private enum SpeakerTables {
    static let identified = ["meeting_speaker_voiceprints", "meeting_speaker_assignments", "meeting_speaker_rejections"]
    /// Identity rows, the names a re-transcription could not place and the record of the ones a merge moved,
    /// all deleted with their meeting.
    static let meetingOwned = identified + ["meeting_speaker_dropped_names", "meeting_people_merge_dropped_names"]
    static let all = meetingOwned + ["meeting_people_merge_speaker_rows"]
}

private struct SpeakerJournalRow { let mergeID: String; let kind: String; let rowKey: String; let originalPersonID: String }
/// The journal rows of one meeting, lifted out before its rows are replaced, and the label of each old print.
private struct SpeakerJournalSnapshot { let rows: [SpeakerJournalRow]; let printLabels: [String: String] }

/// A statement parameter, including the blob that MeetingChatSQL cannot bind.
private enum SpeakerSQLValue {
    case text(String)
    case integer(Int64)
    case real(Double)
    case null
    case blob([Float])
}

extension DictationStore {
    /// Fails with `changedMeanwhile` unless the person applied to the label, on any route, is the one
    /// the caller read. It runs inside the writer's own transaction, so the check and the write
    /// cannot be separated by another process.
    fileprivate func requireAppliedPerson(
        _ expected: SpeakerNameExpectation?,
        meetingID: Int64,
        label: String,
        db: OpaquePointer?
    ) throws {
        guard let expected else { return }
        let current = try MeetingChatSQL.rows(
            """
            SELECT person_id, source, locked FROM meeting_speaker_assignments
            WHERE meeting_id = ? AND speaker_label = ? AND state = 'applied'
            ORDER BY route LIMIT 1
            """,
            [.integer(meetingID), .text(label)],
            db: db
        ) { statement in
            (
                personID: MeetingChatSQL.text(statement, 0),
                source: MeetingChatSQL.text(statement, 1),
                locked: sqlite3_column_int(statement, 2) != 0
            )
        }.first
        guard current?.personID == expected.appliedPersonID else { throw SpeakerAssignmentError.changedMeanwhile }
        if let current {
            if let source = expected.appliedSource, current.source != source.rawValue {
                throw SpeakerAssignmentError.changedMeanwhile
            }
            if let locked = expected.appliedLocked, current.locked != locked {
                throw SpeakerAssignmentError.changedMeanwhile
            }
        }
    }
}
