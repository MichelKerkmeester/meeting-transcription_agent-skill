// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name History SQL
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Shows applied speaker names in the meeting rows that model-written history
/// SQL reads, while the saved transcript keeps its generic labels.
///
/// Names come from the assignment and people tables as strings. No voice table
/// is read here, so no vector can reach a query result.
struct SpeakerNameHistorySQL {
    private let store: DictationStore

    init(databaseURL: URL) {
        store = DictationStore(databaseURL: databaseURL, readOnly: true)
    }

    /// The row text with names applied, or nil when nothing changes, so an
    /// unnamed meeting costs no write.
    func namedText(_ text: String, meetingID: String) -> String? {
        // Only a line that starts with a numbered speaker label can change.
        guard text.contains("Speaker ") || text.contains("speaker "), let id = Int64(meetingID) else { return nil }
        let names: [String: String]
        do {
            names = try store.speakerDisplayNames(meetingID: id)
        } catch {
            fputs("[speaker-identity] history SQL names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return nil
        }
        guard !names.isEmpty else { return nil }
        let named = SpeakerNameLayer.resolve(transcript: text, names: names)
        return named == text ? nil : named
    }
}
