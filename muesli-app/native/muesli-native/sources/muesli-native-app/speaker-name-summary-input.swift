// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Summary Input
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Builds the transcript a saved meeting hands to the summary step, showing the
/// names applied to its speaker labels while the stored transcript stays generic.
///
/// A summary matters more than the labels it reads, so a failure to read the
/// names yields the plain transcript instead of failing the summary.
public enum SpeakerNameSummaryInput {
    public static func transcript(_ raw: String, meetingID: Int64, store: DictationStore) -> String {
        let names: [String: String]
        do {
            // Names are read per call, never cached, so a rename or an undo
            // reaches the very next summary.
            names = try store.speakerDisplayNames(meetingID: meetingID)
        } catch {
            fputs("[speaker-identity] summary names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return raw
        }
        return SpeakerNameLayer.resolve(transcript: raw, names: names)
    }
}
