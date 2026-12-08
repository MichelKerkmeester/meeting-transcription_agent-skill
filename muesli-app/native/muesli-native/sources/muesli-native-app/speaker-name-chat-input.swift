// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Chat Input
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Shows applied speaker names in what a meeting chat model reads, while every
/// stored passage, citation and index row keeps the generic label.
///
/// An answer matters more than the labels it reads, so a failed name read
/// leaves the passage as stored.
enum SpeakerNameChatInput {
    /// Names are read per call and never cached, so a rename reaches the next request.
    static func attachingNames(to evidence: MeetingChatEvidence, databaseURL: URL) -> MeetingChatEvidence {
        var result = evidence
        let meetingIDs = Set(evidence.passages.filter { $0.kind == .transcript }.map(\.meetingID))
        let store = DictationStore(databaseURL: databaseURL, readOnly: true)
        var names: [Int64: [String: String]] = [:]
        for meetingID in meetingIDs.sorted() {
            do {
                let found = try store.speakerDisplayNames(meetingID: meetingID)
                if !found.isEmpty { names[meetingID] = found }
            } catch {
                fputs("[speaker-identity] chat names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            }
        }
        result.speakerNames = names
        return result
    }

    /// Only a transcript line carries a speaker label.
    static func excerpt(_ passage: MeetingChatPassage, names: [Int64: [String: String]]) -> String {
        guard passage.kind == .transcript, let meetingNames = names[passage.meetingID] else {
            return passage.excerpt
        }
        return SpeakerNameLayer.resolve(transcript: passage.excerpt, names: meetingNames)
    }
}
