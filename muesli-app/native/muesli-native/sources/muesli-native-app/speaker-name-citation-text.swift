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

    /// Reads each meeting once, so many citations cost one transcript read per meeting. Called per
    /// display and after every name change, so a rename reaches the next read.
    static func shownExcerpts(for citations: [MeetingChatCitation], databaseURL: URL) -> [String: String] {
        var shown: [String: String] = [:]
        var transcripts: [Int64: String] = [:]
        var names: [Int64: [String: String]] = [:]
        var readMeetings: Set<Int64> = []
        for citation in citations {
            let meetingID = citation.meetingID
            if !readMeetings.contains(meetingID) {
                readMeetings.insert(meetingID)
                if let transcript = readTranscript(meetingID: meetingID, databaseURL: databaseURL) {
                    transcripts[meetingID] = transcript
                }
                names[meetingID] = appliedNames(meetingID: meetingID, databaseURL: databaseURL)
            }
            shown[citation.sourceKey] = SpeakerNameCitationText.excerpt(
                for: citation,
                currentTranscript: transcripts[meetingID] ?? "",
                names: names[meetingID] ?? [:]
            )
        }
        return shown
    }

    /// Gives the shown excerpts now and again after every change of a speaker or person name, until the
    /// caller's task is cancelled. It listens before the first read, so a change during a read is not lost.
    @MainActor
    static func followShownExcerpts(for citations: [MeetingChatCitation], databaseURL: URL, apply: @MainActor ([String: String]) -> Void) async {
        let (changes, continuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let speakerObserver = NotificationCenter.default.addObserver(
            forName: SpeakerNameChanges.didChange,
            object: nil,
            queue: nil
        ) { _ in
            continuation.yield(())
        }
        let peopleObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name.meetingParticipantsDidChange,
            object: nil,
            queue: nil
        ) { _ in
            continuation.yield(())
        }
        defer {
            NotificationCenter.default.removeObserver(speakerObserver)
            NotificationCenter.default.removeObserver(peopleObserver)
        }
        var updates = changes.makeAsyncIterator()
        while true {
            let shown = await Task.detached(priority: .userInitiated) {
                SpeakerNameCitationText.shownExcerpts(for: citations, databaseURL: databaseURL)
            }.value
            guard !Task.isCancelled else { return }
            apply(shown)
            guard await updates.next() != nil else { return }
        }
    }

    /// No names when the current transcript does not hold the excerpt, or when the read fails.
    static func currentNames(meetingID: Int64, excerpt: String, databaseURL: URL) -> [String: String] {
        guard let transcript = readTranscript(meetingID: meetingID, databaseURL: databaseURL),
              !excerpt.isEmpty, transcript.contains(excerpt) else { return [:] }
        return appliedNames(meetingID: meetingID, databaseURL: databaseURL)
    }

    /// A failed read leaves the citation's stored text in place.
    private static func readTranscript(meetingID: Int64, databaseURL: URL) -> String? {
        do {
            return try DictationStore(databaseURL: databaseURL, readOnly: true).meeting(id: meetingID)?.rawTranscript
        } catch {
            fputs("[speaker-identity] citation names unavailable: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return nil
        }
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

    /// For a view that already holds the meeting's transcript and names.
    static func excerpt(for citation: MeetingChatCitation, currentTranscript: String, names: [String: String]) -> String {
        let stored = citation.excerpt
        guard !stored.isEmpty, currentTranscript.contains(stored) else { return stored }
        return SpeakerNameCitationText.excerpt(stored, kind: citation.kind, names: names)
    }
}
