// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name History SQL
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3

/// Shows applied speaker names in the meeting rows that model-written history
/// SQL reads, while the saved transcript keeps its generic labels.
///
/// Names come from the assignment and people tables as strings. No voice table
/// is read here, so no vector can reach a query result.
struct SpeakerNameHistorySQL {
    private struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private static let appliedNamesQuery = """
        SELECT a.meeting_id, a.speaker_label, p.display_name
        FROM source.meeting_speaker_assignments a
        JOIN source.meeting_people p ON p.id = a.person_id
        WHERE a.state = 'applied'
        ORDER BY a.meeting_id, a.speaker_label, a.updated_at DESC, p.display_name
        """

    private let namesByMeeting: [String: [String: String]]

    /// Reads every applied name from the attached source database in one query.
    init(attachedSource db: OpaquePointer) {
        namesByMeeting = Self.appliedNames(db: db)
    }

    /// The row text with names applied, or nil when nothing changes, so an
    /// unnamed meeting costs no write.
    func namedText(_ text: String, meetingID: String) -> String? {
        // Only a line that starts with a numbered speaker label can change.
        guard text.contains("Speaker ") || text.contains("speaker "), let names = namesByMeeting[meetingID] else {
            return nil
        }
        let named = SpeakerNameLayer.resolve(transcript: text, names: names)
        return named == text ? nil : named
    }

    private static func appliedNames(db: OpaquePointer) -> [String: [String: String]] {
        do {
            guard try hasAssignments(db: db) else { return [:] }
            var names: [String: [String: String]] = [:]
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, appliedNamesQuery, -1, &statement, nil) == SQLITE_OK else {
                sqlite3_finalize(statement)
                throw Failure(message: String(cString: sqlite3_errmsg(db)))
            }
            defer { sqlite3_finalize(statement) }
            var rc = sqlite3_step(statement)
            while rc == SQLITE_ROW {
                // The query orders the newest assignment first, so the first name
                // seen for a label is the one the app shows for it.
                if let meeting = text(statement, 0), let label = text(statement, 1), let name = text(statement, 2),
                    names[meeting]?[label] == nil {
                    names[meeting, default: [:]][label] = name
                }
                rc = sqlite3_step(statement)
            }
            guard rc == SQLITE_DONE else { throw Failure(message: String(cString: sqlite3_errmsg(db))) }
            return names
        } catch {
            // A source without the assignment table still answers the query, so a
            // failure here leaves the rows unnamed instead of failing the call.
            fputs("[speaker-identity] history SQL names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return [:]
        }
    }

    private static func hasAssignments(db: OpaquePointer) throws -> Bool {
        var statement: OpaquePointer?
        guard
            sqlite3_prepare_v2(
                db, "SELECT 1 FROM source.sqlite_master WHERE type='table' AND name='meeting_speaker_assignments'", -1,
                &statement, nil) == SQLITE_OK
        else {
            sqlite3_finalize(statement)
            throw Failure(message: String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        let rc = sqlite3_step(statement)
        guard rc == SQLITE_ROW || rc == SQLITE_DONE else { throw Failure(message: String(cString: sqlite3_errmsg(db))) }
        return rc == SQLITE_ROW
    }

    private static func text(_ statement: OpaquePointer?, _ index: Int32) -> String? {
        guard let pointer = sqlite3_column_text(statement, index) else { return nil }
        return String(cString: pointer)
    }
}
