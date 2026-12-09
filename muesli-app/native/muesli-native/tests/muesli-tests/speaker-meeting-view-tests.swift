// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Meeting View Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

/// Records every markdown the detail view hands to its notes pane.
@MainActor
private final class NotesPaneRecorder {
    private(set) var markdowns: [String] = []

    func record(_ markdown: String) {
        markdowns.append(markdown)
    }

    /// The first markdown that holds the text, so a test can wait for a shown name.
    func first(containing text: String) -> String? {
        markdowns.first { $0.contains(text) }
    }

    /// The first markdown past the first `count` entries, so a value shown before a change cannot answer.
    func first(containing text: String, after count: Int) -> String? {
        markdowns.dropFirst(count).first { $0.contains(text) }
    }
}

/// Records one call of an open citation popover's follow closure.
@MainActor
private final class CitationFollowRecorder {
    struct Call {
        let citations: [MeetingChatCitation]
        let databaseURL: URL
    }

    private(set) var calls: [Call] = []

    func record(_ citations: [MeetingChatCitation], databaseURL: URL) {
        calls.append(Call(citations: citations, databaseURL: databaseURL))
    }
}

/// Holds one names read open until the test opens it, so a change can land while that read is pending.
/// A continuation is not released by cancellation, which is what keeps the read pending.
@MainActor
private final class SpeakerNamesReadGate {
    private(set) var starts = 0
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    var isWaiting: Bool { starts > 0 }

    func wait() async {
        guard !isOpen else { return }
        starts += 1
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func open() {
        isOpen = true
        let waiting = waiters
        waiters.removeAll()
        for waiter in waiting {
            waiter.resume()
        }
    }
}

/// Hosts the real detail view and hands it the names read and the notes pane probe.
private struct MeetingDetailHost: View {
    let meeting: MeetingRecord?
    let controller: MuesliController
    let loader: MeetingSpeakerNamesLoader?
    let probe: @MainActor (String) -> Void

    var body: some View {
        var detail = MeetingDetailView(
            meeting: meeting,
            controller: controller,
            appState: controller.appState
        )
        detail.speakerNamesLoader = loader
        detail.notesPaneProbe = probe
        return detail
    }
}

@MainActor
@Suite("Speaker meeting views", .serialized)
struct SpeakerMeetingViewTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let windowSize = NSSize(width: 1_000, height: 720)
    private let readTimeout: TimeInterval = 30

    /// Four labels, so a person still has a second label the transcript could offer.
    private let fourSpeakerTranscript = """
    [00:00:00] Speaker 1: synthetic one
    [00:00:05] Speaker 2: synthetic two
    [00:00:10] Speaker 3: synthetic three
    [00:00:15] Speaker 4: synthetic four
    """

    private let oneSpeakerTranscript = "[00:00:01] Speaker 1: synthetic line"

    @Test("a person named elsewhere is never assigned a second label")
    func namedPersonIsNotAssignedAgain() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: fourSpeakerTranscript)
        let personD = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-d",
            name: "person-d"
        )
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: [personD]
        )

        let names = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await names.reload()
        let dropped = MeetingDroppedSpeakerNamesModel(
            meetingID: meetingID,
            transcript: fourSpeakerTranscript,
            databaseURL: store.resolvedDatabaseURL
        )
        await dropped.reload()
        try #require(
            dropped.entries.contains { $0.personID == personD },
            "The list did not hold the person waiting on a label"
        )

        // An applied row written behind the loaded list leaves that list stale, so only the
        // re-read inside the reassignment can keep the person off a second label.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 3",
                personID: personD,
                source: .voice,
                state: .applied
            )
        )

        await dropped.reassign(personID: personD, label: "Speaker 4", using: names)

        let storedNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(storedNames["Speaker 4"] == nil, "The dropped name took a second label")
        #expect(storedNames["Speaker 3"] == "person-d", "The named label lost its name")
        let rows = try store.speakerAssignments(meetingID: meetingID)
        let wroteSecondLabel = rows.contains { $0.speakerLabel == "Speaker 4" }
        #expect(!wroteSecondLabel, "An assignment was written for the second label")
    }

    @Test("a person named nowhere takes the label the reader picks")
    func unnamedDroppedPersonTakesTheChosenLabel() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: fourSpeakerTranscript)
        let personE = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-e",
            name: "person-e"
        )
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: [personE]
        )

        let names = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await names.reload()
        let dropped = MeetingDroppedSpeakerNamesModel(
            meetingID: meetingID,
            transcript: fourSpeakerTranscript,
            databaseURL: store.resolvedDatabaseURL
        )
        await dropped.reload()
        try #require(
            dropped.entries.contains { $0.personID == personE },
            "The list did not hold the person waiting on a label"
        )
        try #require(
            names.names.isEmpty,
            "A label already carried a name, so the choice below was never the only way to name this person"
        )

        // No label holds this person, so the assignment can only come from the reassignment itself.
        await dropped.reassign(personID: personE, label: "Speaker 2", using: names)

        let storedNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(storedNames == ["Speaker 2": "person-e"], "The chosen label did not take the dropped name")
        let rows = try store.speakerAssignments(meetingID: meetingID)
        let applied = rows.first { $0.speakerLabel == "Speaker 2" && $0.state == .applied }
        #expect(applied?.personID == personE, "No applied assignment was written for the chosen label")
        let stillWaiting = dropped.entries.contains { $0.personID == personE }
        #expect(!stillWaiting, "The list kept waiting after the label took the name")
    }

    @Test("the shown meeting follows a rename")
    func shownMeetingFollowsARename() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: oneSpeakerTranscript)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "Person A"
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let meeting = try #require(try store.meeting(id: meetingID))
        let configStore = makeTestConfigStore(supportDirectory: directory)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )

        let recorder = NotesPaneRecorder()
        let (host, window) = hostDetail(
            showing: meeting,
            controller: controller,
            probe: { recorder.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { recorder.first(containing: "Person A:") != nil }) else {
            Issue.record("The notes pane never showed the applied name")
            return
        }
        let shownBeforeRename = recorder.markdowns.count

        // A renamed contact reaches the app as a fresh participant snapshot of the same identity.
        try await controller.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:person-a",
                displayName: "Person B",
                emailAddress: nil
            )
        )

        guard await pump(host, timeout: readTimeout, until: {
            recorder.first(containing: "Person B:", after: shownBeforeRename) != nil
        }) else {
            Issue.record("The notes pane kept the old name after the rename")
            return
        }
        let markdown = try #require(recorder.first(containing: "Person B:", after: shownBeforeRename))
        #expect(!markdown.contains("Person A:"), "The notes pane showed the old name beside the new one")
    }

    @Test("a rename during the first names read still reaches the view")
    func renameDuringFirstNamesReadReachesView() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: oneSpeakerTranscript)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "Person A"
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "Person B"
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let meeting = try #require(try store.meeting(id: meetingID))
        let configStore = makeTestConfigStore(supportDirectory: directory)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )

        let gate = SpeakerNamesReadGate()
        let loader: MeetingSpeakerNamesLoader = { loadedID, readingController in
            let names = await MeetingSpeakerNamesModel.loaded(meetingID: loadedID, controller: readingController)
            await gate.wait()
            return names
        }
        let recorder = NotesPaneRecorder()
        let (host, window) = hostDetail(
            showing: meeting,
            controller: controller,
            loader: loader,
            probe: { recorder.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { gate.isWaiting }) else {
            Issue.record("The first names read never started")
            return
        }

        // The view holds no model yet, so the posted change finds nothing to reload.
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personB)
        // The hosted view only handles the posted change while its run loop turns.
        _ = await pump(host, timeout: 0.5, until: { false })

        gate.open()

        guard await pump(host, timeout: readTimeout, until: { recorder.first(containing: "Person B:") != nil }) else {
            Issue.record("The notes pane kept the name the read found before the change")
            return
        }
        let markdown = try #require(recorder.first(containing: "Person B:"))
        #expect(!markdown.contains("Person A:"), "The notes pane showed the name the read found before the change")
    }

    @Test("an open citation popover follows names")
    func openCitationPopoverFollowsNames() async throws {
        _ = NSApplication.shared
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: oneSpeakerTranscript)
        let citation = makeCitation(meetingID: meetingID)
        let databaseURL = store.resolvedDatabaseURL
        let coordinator = MeetingChatCoordinator(databaseURL: databaseURL)
        let follow = CitationFollowRecorder()

        let size = windowSize
        let host = NSHostingView(
            rootView: MeetingChatCitationView(
                citation: citation,
                coordinator: coordinator,
                onOpen: {},
                follow: { citations, followURL, apply in
                    follow.record(citations, databaseURL: followURL)
                    apply([:])
                }
            )
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        )
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { !follow.calls.isEmpty }) else {
            Issue.record("The open popover never followed its citation")
            return
        }
        let call = try #require(follow.calls.first)
        #expect(call.citations == [citation], "The popover did not follow the passage it shows")
        #expect(call.databaseURL == databaseURL)
        let followedOnlyItsCitation = follow.calls.allSatisfy { $0.citations == [citation] }
        #expect(followedOnlyItsCitation, "The popover followed a citation it does not show")
    }

    @Test("a full grouper still takes a new voice")
    func fullGrouperTakesANewVoice() throws {
        var grouper = LiveSpeakerGrouper(
            groupingSimilarity: 0.8,
            candidateSegments: 2,
            candidateSeconds: 600,
            maximumVoices: 4
        )

        for index in 0..<4 {
            _ = grouper.add(embedding: syntheticVoice(index), seconds: 2)
        }
        #expect(grouper.voiceCount == 0, "A single chunk of a voice confirmed it")

        let firstNewChunk = grouper.add(embedding: syntheticVoice(4), seconds: 2)
        #expect(firstNewChunk == nil, "The first chunk of a new voice confirmed it")
        let secondNewChunk = grouper.add(embedding: syntheticVoice(4), seconds: 2)
        let voice = try #require(secondNewChunk, "A full table dropped the new voice")
        #expect(grouper.voiceCount == 1)
        let centroid = try #require(grouper.centroid(of: voice))
        #expect(abs(centroid[4] - 1) < 0.001, "The confirmed voice does not hold the chunks that made it")
    }

    /// A meeting with no structured notes, so its notes pane falls back to the raw transcript.
    private func makeMeeting(
        in store: DictationStore,
        title: String = "synthetic-meeting",
        transcript: String
    ) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        identifier: String,
        name: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func makeCitation(meetingID: Int64) -> MeetingChatCitation {
        MeetingChatCitation(
            sourceKey: "synthetic-1",
            meetingID: meetingID,
            title: "synthetic-meeting",
            startDate: meetingStart,
            kind: .transcript,
            excerpt: "synthetic line",
            range: MeetingChatTextRange(location: 0, length: 14),
            timestamp: "00:00:01",
            revision: "1"
        )
    }

    /// One-hot vector naming one synthetic voice direction.
    private func syntheticVoice(_ index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: 8)
        values[index] = 1
        return values
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-meeting-view-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func makeStore(in directory: URL) throws -> DictationStore {
        let store = DictationStore(databaseURL: directory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        return store
    }

    /// Hosts the real detail view in a borderless window that is never ordered on screen.
    private func hostDetail(
        showing meeting: MeetingRecord?,
        controller: MuesliController,
        loader: MeetingSpeakerNamesLoader? = nil,
        probe: @escaping @MainActor (String) -> Void
    ) -> (host: NSView, window: NSWindow) {
        _ = NSApplication.shared
        let size = windowSize
        let host = NSHostingView(
            rootView: MeetingDetailHost(meeting: meeting, controller: controller, loader: loader, probe: probe)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
        )
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        return (host, window)
    }

    /// Lays the hosted view out until the condition holds or the timeout passes, so tasks the view
    /// started get the run loop time they need to run and render.
    private func pump(
        _ host: NSView,
        timeout: TimeInterval,
        until condition: @escaping @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            host.layoutSubtreeIfNeeded()
            if condition() { return true }
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(20))
        }
        host.layoutSubtreeIfNeeded()
        return condition()
    }
}
