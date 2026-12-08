// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Citation Text
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The text a chat citation shows, with applied speaker names. The citation
/// itself keeps the stored excerpt, because opening it finds the passage by
/// that exact text.
enum SpeakerNameCitationText {
    /// Names are read per call and never cached, so a rename reaches the next open. Names describe the
    /// current labels, so they are applied only while the cited text still sits in the meeting's current
    /// transcript. After a re-transcription renumbers the voices, the stored excerpt shows as written.
    static func displayedExcerpt(for citation: MeetingChatCitation, databaseURL: URL) async -> String {
        guard citation.kind == .transcript else { return citation.excerpt }
        let meetingID = citation.meetingID
        let cited = citation.excerpt
        let names = await Task.detached(priority: .userInitiated) {
            SpeakerNameCitationText.currentNames(meetingID: meetingID, excerpt: cited, databaseURL: databaseURL)
        }.value
        return excerpt(citation.excerpt, kind: citation.kind, names: names)
    }

    /// No names when the current transcript does not hold the excerpt, or when the read fails.
    static func currentNames(meetingID: Int64, excerpt: String, databaseURL: URL) -> [String: String] {
        let transcript: String?
        do {
            transcript = try DictationStore(databaseURL: databaseURL, readOnly: true).meeting(id: meetingID)?.rawTranscript
        } catch {
            fputs("[speaker-identity] citation names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return [:]
        }
        guard let transcript, !excerpt.isEmpty, transcript.contains(excerpt) else { return [:] }
        return appliedNames(meetingID: meetingID, databaseURL: databaseURL)
    }

    /// A failed read shows the stored excerpt, because the passage matters more than its labels.
    static func appliedNames(meetingID: Int64, databaseURL: URL) -> [String: String] {
        do {
            return try DictationStore(databaseURL: databaseURL, readOnly: true).speakerDisplayNames(meetingID: meetingID)
        } catch {
            fputs("[speaker-identity] citation names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return [:]
        }
    }

    /// Only a transcript line carries a speaker label.
    static func excerpt(_ excerpt: String, kind: MeetingChatSourceKind, names: [String: String]) -> String {
        guard kind == .transcript, !names.isEmpty else { return excerpt }
        return SpeakerNameLayer.resolve(transcript: excerpt, names: names)
    }
}
