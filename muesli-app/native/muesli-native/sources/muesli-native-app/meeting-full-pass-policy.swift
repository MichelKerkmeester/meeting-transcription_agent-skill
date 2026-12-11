// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Full Pass Policy
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The transcript and notes a meeting held when its automatic full pass
/// started. The pass replaces the text only while the meeting still matches,
/// so an edit made while it ran is kept.
struct MeetingFullPassGuard: Equatable, Sendable {
    let transcript: String
    let formattedNotes: String

    func allowsReplacing(transcript: String, formattedNotes: String) -> Bool {
        self.transcript == transcript && self.formattedNotes == formattedNotes
    }
}

/// Decides when a meeting that has just finished gets a full pass over its
/// saved recording without the user asking for one.
enum MeetingFullPassPolicy {
    static func shouldStart(
        enabled: Bool,
        savedRecordingPath: String?,
        awaitingRetentionDecision: Bool,
        status: MeetingStatus
    ) -> Bool {
        guard enabled, !awaitingRetentionDecision, status == .completed else { return false }
        guard let savedRecordingPath,
              !savedRecordingPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return true
    }
}
