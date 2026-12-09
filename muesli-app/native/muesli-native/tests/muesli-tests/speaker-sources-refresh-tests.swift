// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sources Refresh Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

private let syntheticTranscript = [
    "[00:00:01] Speaker 1: synthetic line one",
    "[00:00:05] Speaker 2: synthetic line two",
].joined(separator: "\n")

// The excerpts an open sources list was last shown. The follow call applies
// every read on the main actor, so the test reads them there too.
@MainActor
private final class ShownSources {
    var excerpts: [String: String] = [:]
}

@MainActor
@Suite("Speaker sources list refresh", .serialized)
struct SpeakerSourcesRefreshTests {
    private struct Fixture {
        let url: URL
        let store: DictationStore
        let meetingID: Int64
        let teachingMeetingID: Int64
        let personA: String
        let citation: MeetingChatCitation
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-sources-refresh-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        // The person is named on a second meeting, so the cited meeting keeps
        // the transcript the citation points into.
        let teachingMeetingID = try store.insertMeeting(
            title: "Synthetic teaching",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(-600),
            endTime: meetingStart.addingTimeInterval(-540),
            rawTranscript: "[00:00:01] Speaker 1: synthetic other line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personA = try makePerson(
            in: store,
            meetingID: teachingMeetingID,
            identifier: "contact:a",
            name: "Person A",
            emailAddress: "synthetic-key-a"
        )
        let meetingID = try store.insertMeeting(
            title: "Synthetic review",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: syntheticTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let excerpt = "[00:00:01] Speaker 1: synthetic line one"
        let citation = MeetingChatCitation(
            sourceKey: "1",
            meetingID: meetingID,
            title: "Synthetic review",
            startDate: meetingStart,
            kind: .transcript,
            excerpt: excerpt,
            range: MeetingChatTextRange(location: 0, length: excerpt.count),
            timestamp: "00:00:01",
            revision: "1"
        )
        return Fixture(
            url: url,
            store: store,
            meetingID: meetingID,
            teachingMeetingID: teachingMeetingID,
            personA: personA,
            citation: citation
        )
    }

    /// A merge needs two people who share one contact key, so the caller picks the key.
    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        identifier: String,
        name: String,
        emailAddress: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: emailAddress
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    /// The controller writes the new name and posts the change an open list listens for.
    private func renamePerson(
        _ name: String,
        in fixture: Fixture,
        via controller: MuesliController
    ) async throws {
        try await controller.attachMeetingParticipant(
            meetingID: fixture.teachingMeetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: name,
                emailAddress: "synthetic-key-a"
            )
        )
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }

    private func waitForShownName(
        _ name: String,
        in shown: ShownSources,
        sourceKey: String
    ) async -> Bool {
        await waitUntil {
            shown.excerpts[sourceKey]?.contains("\(name): synthetic line one") == true
        }
    }

    @Test("an open sources list shows the new name after the speaker is reassigned")
    func showsNewNameAfterReassignment() async throws {
        let fixture = try makeFixture()
        let citation = fixture.citation
        let databaseURL = fixture.url
        let shown = ShownSources()
        let task = Task { @MainActor in
            await SpeakerNameCitationText.followShownExcerpts(for: [citation], databaseURL: databaseURL) {
                shown.excerpts = $0
            }
        }
        #expect(await waitForShownName("Person A", in: shown, sourceKey: citation.sourceKey))

        let personB = try makePerson(
            in: fixture.store,
            meetingID: fixture.teachingMeetingID,
            identifier: "contact:b",
            name: "Person B",
            emailAddress: "synthetic-key-b"
        )
        try fixture.store.confirmSpeaker(
            meetingID: fixture.meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personB
        )

        #expect(await waitForShownName("Person B", in: shown, sourceKey: citation.sourceKey))

        task.cancel()
        await task.value
    }

    @Test("an open sources list shows the other name after two people are merged")
    func showsOtherNameAfterMerge() async throws {
        let fixture = try makeFixture()
        let citation = fixture.citation
        let databaseURL = fixture.url
        let shown = ShownSources()
        let task = Task { @MainActor in
            await SpeakerNameCitationText.followShownExcerpts(for: [citation], databaseURL: databaseURL) {
                shown.excerpts = $0
            }
        }
        #expect(await waitForShownName("Person A", in: shown, sourceKey: citation.sourceKey))

        let personB = try makePerson(
            in: fixture.store,
            meetingID: fixture.teachingMeetingID,
            identifier: "contact:b",
            name: "Person B",
            emailAddress: "synthetic-key-a"
        )
        try fixture.store.mergeMeetingPeople(targetID: personB, sourceID: fixture.personA)

        #expect(await waitForShownName("Person B", in: shown, sourceKey: citation.sourceKey))

        task.cancel()
        await task.value
    }

    @Test("an open sources list reads again when participants change")
    func readsAgainWhenParticipantsChange() async throws {
        let fixture = try makeFixture()
        let citation = fixture.citation
        let databaseURL = fixture.url
        let shown = ShownSources()
        let task = Task { @MainActor in
            await SpeakerNameCitationText.followShownExcerpts(for: [citation], databaseURL: databaseURL) {
                shown.excerpts = $0
            }
        }
        #expect(await waitForShownName("Person A", in: shown, sourceKey: citation.sourceKey))

        // A contact rename reaches the app as a participant change the controller posts.
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: databaseURL.deletingLastPathComponent(),
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: fixture.store,
            configStore: makeTestConfigStore(supportDirectory: databaseURL.deletingPathExtension())
        )
        try await renamePerson("Person B", in: fixture, via: controller)

        #expect(await waitForShownName("Person B", in: shown, sourceKey: citation.sourceKey))

        task.cancel()
        await task.value
    }
}
