// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Test Support
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing

/// A synthetic library for the speaker command suites: a temporary store, meetings with
/// invented transcripts and invented people. Nothing here reads the operator's library.
struct SpeakerCLIFixture {
    let url: URL
    let store: DictationStore
    let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    static let transcript = "[10:00:01] Speaker 1: synthetic line one\n[10:00:02] Speaker 2: synthetic line two\n[10:00:03] Speaker 1: synthetic line three\n[10:00:04] Others: synthetic reply"

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-cli-\(UUID().uuidString).db")
        store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
    }

    func meeting(title: String = "Synthetic meeting", transcript: String = SpeakerCLIFixture.transcript, recordingPath: String? = nil, startOffset: TimeInterval = 0) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(startOffset),
            endTime: meetingStart.addingTimeInterval(startOffset + 120),
            rawTranscript: transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingPath
        )
    }

    func person(in meetingID: Int64, identifier: String, name: String) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(participantIdentifier: identifier, displayName: name, emailAddress: nil)
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    func basis(_ index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    func voiceprint(
        meetingID: Int64,
        label: String = "Speaker 1",
        route: SpeakerAudioRoute = .system,
        embedding: [Float],
        seconds: Double = 30,
        batchID: String? = nil
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: route,
                speakerLabel: label,
                speakerKey: "\(route.rawValue):\(label)",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: seconds,
                sampleStart: 0,
                sampleEnd: seconds,
                batchID: batchID
            ),
        ])
    }

    func suggest(meetingID: Int64, label: String, personID: String, score: Float, route: SpeakerAudioRoute = .system, batchID: String? = nil) throws {
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: route,
                speakerLabel: label,
                personID: personID,
                score: score,
                source: .voice,
                state: .suggested,
                locked: false,
                batchID: batchID
            )
        )
    }

    /// Runs SQL on a connection of its own, as another process would, outside the store's calls.
    func execute(_ sql: String) {
        Self.execute(sql, at: url)
    }

    /// The same for a closure that may hold only the store's path, such as a fake speaker model.
    static func execute(_ sql: String, at url: URL) {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK, "\(sql)")
    }

    /// Splits a printed command the way a shell does, honoring single quotes and a backslash outside them.
    static func shellWords(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var inWord = false
        var quoted = false
        var escaped = false
        for character in text {
            if escaped {
                current.append(character)
                escaped = false
                inWord = true
            } else if quoted {
                if character == "'" { quoted = false } else { current.append(character) }
            } else if character == "'" {
                quoted = true
                inWord = true
            } else if character == "\\" {
                escaped = true
            } else if character == " " {
                if inWord { words.append(current) }
                current = ""
                inWord = false
            } else {
                current.append(character)
                inWord = true
            }
        }
        if inWord { words.append(current) }
        return words
    }
}
