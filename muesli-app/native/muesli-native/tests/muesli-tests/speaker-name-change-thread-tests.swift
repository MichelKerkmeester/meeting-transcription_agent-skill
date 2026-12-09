// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Change Thread Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

/// Records whether each speaker-name notification reached the view on the main thread.
/// A lock keeps it usable from the thread that posts the change.
private final class SpeakerNameChangeProbeRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(name: Notification.Name, isMainThread: Bool)] = []

    func record(_ name: Notification.Name, _ isMainThread: Bool) {
        lock.lock()
        entries.append((name: name, isMainThread: isMainThread))
        lock.unlock()
    }

    /// The thread flags of one notification, so another suite's post cannot stand in for it.
    func flags(for name: Notification.Name) -> [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return entries.filter { $0.name == name }.map(\.isMainThread)
    }
}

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

/// Hosts the real detail view and hands it the name-change probe and the notes pane probe.
private struct MeetingDetailHost: View {
    let meeting: MeetingRecord?
    let controller: MuesliController
    let nameChangeProbe: @MainActor (Notification.Name, Bool) -> Void
    let notesProbe: @MainActor (String) -> Void

    var body: some View {
        var detail = MeetingDetailView(
            meeting: meeting,
            controller: controller,
            appState: controller.appState
        )
        detail.speakerNameChangeProbe = nameChangeProbe
        detail.notesPaneProbe = notesProbe
        return detail
    }
}

@MainActor
@Suite("Speaker name notifications reach the meeting view on the main thread", .serialized)
struct SpeakerNameChangeThreadTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let windowSize = NSSize(width: 1_000, height: 720)
    private let readTimeout: TimeInterval = 30

    private let oneSpeakerTranscript = "[00:00:01] Speaker 1: synthetic line"

    @Test("a plain subscriber sees the same detached post off the main thread")
    func plainSubscriberSeesTheDetachedPostOffMain() async {
        // The control for the two tests below: they would prove nothing if the post were
        // delivered on the main thread anyway, so a direct subscription must see it elsewhere.
        let probes = SpeakerNameChangeProbeRecorder()
        let token = NotificationCenter.default.addObserver(
            forName: SpeakerNameChanges.didChange,
            object: nil,
            queue: nil
        ) { _ in
            probes.record(SpeakerNameChanges.didChange, Thread.isMainThread)
        }
        defer { NotificationCenter.default.removeObserver(token) }

        await Task.detached { SpeakerNameChanges.post() }.value

        // Other suites may post too, so the control asks only that this post was seen off the main thread.
        #expect(probes.flags(for: SpeakerNameChanges.didChange).contains(false), "The post was not made off the main thread")
    }

    @Test("a name change posted from a detached task reaches the view on the main thread")
    func nameChangeFromDetachedTaskReachesViewOnMainThread() async throws {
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
        let controller = makeController(in: directory, store: store)

        let names = NotesPaneRecorder()
        let probes = SpeakerNameChangeProbeRecorder()
        let (host, window) = hostDetail(
            showing: meeting,
            controller: controller,
            nameChangeProbe: { probes.record($0, $1) },
            notesProbe: { names.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { names.first(containing: "Person A:") != nil }) else {
            Issue.record("The notes pane never showed the applied name")
            return
        }
        let shownBeforeChange = names.markdowns.count
        // The hosted view only handles a posted change while its run loop turns.
        _ = await pump(host, timeout: 0.5, until: { false })

        // A rename, a merge or an edit in another window writes off the main thread and posts from there.
        try await Task.detached {
            try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personB)
        }.value

        guard await pump(host, timeout: readTimeout, until: {
            names.first(containing: "Person B:", after: shownBeforeChange) != nil
        }) else {
            Issue.record("The notes pane kept the old name after a change posted off the main thread")
            return
        }
        let flags = probes.flags(for: SpeakerNameChanges.didChange)
        #expect(!flags.isEmpty, "The view never received the name change")
        let allArrivedOnTheMainThread = flags.allSatisfy { $0 }
        #expect(allArrivedOnTheMainThread, "A name change reached the view off the main thread")
    }

    @Test("a participants change posted from a detached task reaches the view on the main thread")
    func participantsChangeFromDetachedTaskReachesViewOnMainThread() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try makeStore(in: directory)
        let meetingID = try makeMeeting(in: store, transcript: oneSpeakerTranscript)
        let meeting = try #require(try store.meeting(id: meetingID))
        let controller = makeController(in: directory, store: store)

        let names = NotesPaneRecorder()
        let probes = SpeakerNameChangeProbeRecorder()
        let (host, window) = hostDetail(
            showing: meeting,
            controller: controller,
            nameChangeProbe: { probes.record($0, $1) },
            notesProbe: { names.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { !names.markdowns.isEmpty }) else {
            Issue.record("The notes pane never showed the meeting")
            return
        }
        // The hosted view only handles a posted change while its run loop turns.
        _ = await pump(host, timeout: 0.5, until: { false })

        // A participant edit made behind the view posts the change from the thread that wrote it.
        await Task.detached {
            NotificationCenter.default.post(name: .meetingParticipantsDidChange, object: meetingID)
        }.value

        guard await pump(host, timeout: readTimeout, until: { !probes.flags(for: .meetingParticipantsDidChange).isEmpty }) else {
            Issue.record("The view never received the participants change")
            return
        }
        let flags = probes.flags(for: .meetingParticipantsDidChange)
        let allArrivedOnTheMainThread = flags.allSatisfy { $0 }
        #expect(allArrivedOnTheMainThread, "A participants change reached the view off the main thread")
    }

    /// A meeting with no structured notes, so its notes pane falls back to the raw transcript.
    private func makeMeeting(in store: DictationStore, transcript: String) throws -> Int64 {
        try store.insertMeeting(
            title: "synthetic-meeting",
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

    private func makeController(in directory: URL, store: DictationStore) -> MuesliController {
        let configStore = makeTestConfigStore(supportDirectory: directory)
        configStore.save(AppConfig())
        return MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-name-change-thread-\(UUID().uuidString)", isDirectory: true)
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
        nameChangeProbe: @escaping @MainActor (Notification.Name, Bool) -> Void,
        notesProbe: @escaping @MainActor (String) -> Void
    ) -> (host: NSView, window: NSWindow) {
        _ = NSApplication.shared
        let size = windowSize
        let host = NSHostingView(
            rootView: MeetingDetailHost(
                meeting: meeting,
                controller: controller,
                nameChangeProbe: nameChangeProbe,
                notesProbe: notesProbe
            )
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
