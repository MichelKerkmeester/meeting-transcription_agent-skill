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
// every read on the main actor, so the test reads them there too, and each
// applied read resumes a waiting test. A wait therefore ends when the read
// arrives, because a loaded machine can delay a read without reordering it.
@MainActor
private final class ShownSources {
    /// A read arrives far sooner than this. The bound exists only so a wedged
    /// follow call reports a failure instead of hanging the run.
    private static let hangGuard: Duration = .seconds(60)

    private struct Waiter {
        let name: String
        let sourceKey: String
        let continuation: CheckedContinuation<Bool, Never>
    }

    private(set) var excerpts: [String: String] = [:]
    private var waiters: [Int: Waiter] = [:]
    private var nextWaiterID = 0

    func apply(_ next: [String: String]) {
        excerpts = next
        let met = waiters.filter { shows($0.value.name, sourceKey: $0.value.sourceKey) }
        for (id, waiter) in met {
            waiters[id] = nil
            waiter.continuation.resume(returning: true)
        }
    }

    /// True when the applied read names `name` as the speaker of the cited line.
    func shows(_ name: String, sourceKey: String) -> Bool {
        excerpts[sourceKey]?.contains("\(name): synthetic line one") == true
    }

    /// Answers as soon as a read shows `name`, and answers at once when an
    /// earlier read already did.
    func waitUntilShown(_ name: String, sourceKey: String) async -> Bool {
        if shows(name, sourceKey: sourceKey) { return true }
        let id = nextWaiterID
        nextWaiterID += 1
        // Nothing suspends between this task and the registration below, and the
        // main actor runs one at a time, so the guard cannot pass the wait by.
        let guardTask = Task { @MainActor in
            try? await Task.sleep(for: Self.hangGuard)
            waiters.removeValue(forKey: id)?.continuation.resume(returning: false)
        }
        let shown = await withCheckedContinuation { continuation in
            waiters[id] = Waiter(name: name, sourceKey: sourceKey, continuation: continuation)
        }
        guardTask.cancel()
        return shown
    }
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

    @Test("an open sources list shows the new name after the speaker is reassigned")
    func showsNewNameAfterReassignment() async throws {
        let fixture = try makeFixture()
        let citation = fixture.citation
        let databaseURL = fixture.url
        let shown = ShownSources()
        let task = Task { @MainActor in
            await SpeakerNameCitationText.followShownExcerpts(for: [citation], databaseURL: databaseURL) {
                shown.apply($0)
            }
        }
        #expect(await shown.waitUntilShown("Person A", sourceKey: citation.sourceKey))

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

        #expect(await shown.waitUntilShown("Person B", sourceKey: citation.sourceKey))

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
                shown.apply($0)
            }
        }
        #expect(await shown.waitUntilShown("Person A", sourceKey: citation.sourceKey))

        let personB = try makePerson(
            in: fixture.store,
            meetingID: fixture.teachingMeetingID,
            identifier: "contact:b",
            name: "Person B",
            emailAddress: "synthetic-key-a"
        )
        try fixture.store.mergeMeetingPeople(targetID: personB, sourceID: fixture.personA)

        #expect(await shown.waitUntilShown("Person B", sourceKey: citation.sourceKey))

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
                shown.apply($0)
            }
        }
        #expect(await shown.waitUntilShown("Person A", sourceKey: citation.sourceKey))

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

        #expect(await shown.waitUntilShown("Person B", sourceKey: citation.sourceKey))

        task.cancel()
        await task.value
    }
}
