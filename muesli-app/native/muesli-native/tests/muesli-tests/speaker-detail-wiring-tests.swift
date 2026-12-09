// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Detail Wiring Tests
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

    var last: String? { markdowns.last }

    func record(_ markdown: String) {
        markdowns.append(markdown)
    }

    func first(containing text: String) -> String? {
        markdowns.first { $0.contains(text) }
    }
}

/// Records which meeting each names read was asked for, and which reads ran to the end.
@MainActor
private final class NamesReadSpy {
    private(set) var calls: [Int64] = []
    private(set) var finishes: [Int64] = []

    func recordCall(_ meetingID: Int64) {
        calls.append(meetingID)
    }

    func recordFinish(_ meetingID: Int64) {
        finishes.append(meetingID)
    }
}

/// Records, for each render, the meeting shown and the meeting whose names model the transcript gets.
@MainActor
private final class TranscriptNamesRecorder {
    private(set) var pairs: [(shown: Int64, names: Int64?)] = []

    func record(_ shown: Int64, _ names: Int64?) {
        pairs.append((shown, names))
    }
}

/// Holds one names read open until the test opens it, so the read outlives the task that started it.
/// A continuation is not released by cancellation, which is what keeps the read pending.
@MainActor
private final class NamesReadGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !isOpen else { return }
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

/// The meeting the hosted detail view shows, so a switch keeps that view's identity and its state.
@MainActor
@Observable
private final class ShownMeeting {
    var meeting: MeetingRecord?

    init(_ meeting: MeetingRecord?) {
        self.meeting = meeting
    }
}

/// Hosts the real detail view for the meeting in the holder and hands it the two seams under test.
private struct MeetingDetailHost: View {
    let shown: ShownMeeting
    let controller: MuesliController
    let loader: MeetingSpeakerNamesLoader?
    let probe: @MainActor (String) -> Void
    var transcriptProbe: (@MainActor (Int64, Int64?) -> Void)? = nil

    var body: some View {
        var detail = MeetingDetailView(
            meeting: shown.meeting,
            controller: controller,
            appState: controller.appState
        )
        detail.speakerNamesLoader = loader
        detail.notesPaneProbe = probe
        detail.transcriptNamesProbe = transcriptProbe
        return detail
    }
}

@MainActor
@Suite("Speaker meeting detail wiring", .serialized)
struct SpeakerDetailWiringTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let windowSize = NSSize(width: 1_000, height: 720)
    private let readTimeout: TimeInterval = 30

    @Test("the notes pane fallback shows applied names")
    func notesPaneFallbackShowsAppliedNames() async throws {
        let (controller, store, directory) = try makeController()
        defer { try? FileManager.default.removeItem(at: directory) }
        let meetingID = try makeMeeting(
            in: store,
            title: "synthetic-alpha",
            transcript: "[00:00:01] Speaker 1: alpha words"
        )
        try nameSpeaker(
            "Person A",
            identifier: "contact:person-a",
            meetingID: meetingID,
            label: "Speaker 1",
            in: store
        )
        let meeting = try #require(try store.meeting(id: meetingID))
        openInNotesPane(meeting, in: controller.appState)

        let recorder = NotesPaneRecorder()
        let loader: MeetingSpeakerNamesLoader = { loadedID, controller in
            await MeetingSpeakerNamesModel.loaded(meetingID: loadedID, controller: controller)
        }
        let (host, window) = hostDetail(
            showing: ShownMeeting(meeting),
            controller: controller,
            loader: loader,
            probe: { recorder.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { recorder.first(containing: "Person A:") != nil }) else {
            Issue.record("The notes pane never showed the applied name")
            return
        }
        let markdown = try #require(recorder.first(containing: "Person A:"))
        #expect(markdown.contains("## Raw Transcript"), "The notes pane did not fall back to the raw transcript")
    }

    @Test("a late names read never replaces the next meeting's names")
    func lateNamesReadNeverReplacesNextMeeting() async throws {
        let (controller, store, directory) = try makeController()
        defer { try? FileManager.default.removeItem(at: directory) }
        let firstID = try makeMeeting(
            in: store,
            title: "synthetic-alpha",
            transcript: "[00:00:01] Speaker 1: alpha words"
        )
        let secondID = try makeMeeting(
            in: store,
            title: "synthetic-beta",
            transcript: "[00:00:01] Speaker 1: beta words"
        )
        try nameSpeaker(
            "Person A",
            identifier: "contact:person-a",
            meetingID: firstID,
            label: "Speaker 1",
            in: store
        )
        try nameSpeaker(
            "Person B",
            identifier: "contact:person-b",
            meetingID: secondID,
            label: "Speaker 1",
            in: store
        )
        let first = try #require(try store.meeting(id: firstID))
        let second = try #require(try store.meeting(id: secondID))
        openInNotesPane(first, in: controller.appState)

        let shown = ShownMeeting(first)
        let spy = NamesReadSpy()
        let gate = NamesReadGate()
        let recorder = NotesPaneRecorder()
        let loader: MeetingSpeakerNamesLoader = { meetingID, controller in
            spy.recordCall(meetingID)
            if meetingID == firstID {
                await gate.wait()
            }
            let model = await MeetingSpeakerNamesModel.loaded(meetingID: meetingID, controller: controller)
            spy.recordFinish(meetingID)
            return model
        }
        let (host, window) = hostDetail(
            showing: shown,
            controller: controller,
            loader: loader,
            probe: { recorder.record($0) }
        )
        defer { window.contentView = nil }

        guard await pump(host, timeout: readTimeout, until: { spy.calls.contains(firstID) }) else {
            Issue.record("The first meeting's names read never started")
            return
        }

        shown.meeting = second

        guard await pump(host, timeout: readTimeout, until: { recorder.first(containing: "Person B:") != nil }) else {
            Issue.record("The second meeting's name never reached the notes pane")
            return
        }

        gate.open()

        guard await pump(host, timeout: readTimeout, until: { spy.finishes.contains(firstID) }) else {
            Issue.record("The first meeting's names read never finished")
            return
        }
        // The cancelled read has returned by now; give its state write, if there were one, time to render.
        try await Task.sleep(for: .milliseconds(500))

        let lastMarkdown = try #require(recorder.last)
        #expect(lastMarkdown.contains("Person B:"), "A cancelled names read replaced the next meeting's names")
    }

    @Test("a meeting switch never hands the transcript the previous meeting's names")
    func meetingSwitchHidesPreviousNames() async throws {
        let (controller, store, directory) = try makeController()
        defer { try? FileManager.default.removeItem(at: directory) }
        let firstID = try makeMeeting(
            in: store,
            title: "synthetic-alpha",
            transcript: "[00:00:01] Speaker 1: alpha words"
        )
        let secondID = try makeMeeting(
            in: store,
            title: "synthetic-beta",
            transcript: "[00:00:01] Speaker 1: beta words"
        )
        try nameSpeaker(
            "Person A",
            identifier: "contact:person-a",
            meetingID: firstID,
            label: "Speaker 1",
            in: store
        )
        let first = try #require(try store.meeting(id: firstID))
        let second = try #require(try store.meeting(id: secondID))

        let shown = ShownMeeting(first)
        let spy = NamesReadSpy()
        let gate = NamesReadGate()
        let transcript = TranscriptNamesRecorder()
        let loader: MeetingSpeakerNamesLoader = { meetingID, controller in
            spy.recordCall(meetingID)
            if meetingID == secondID {
                await gate.wait()
            }
            return await MeetingSpeakerNamesModel.loaded(meetingID: meetingID, controller: controller)
        }
        var host = MeetingDetailHost(shown: shown, controller: controller, loader: loader, probe: { _ in })
        host.transcriptProbe = { transcript.record($0, $1) }
        let (view, window) = hostView(host)
        defer { window.contentView = nil }

        guard await pump(view, timeout: readTimeout, until: {
            transcript.pairs.contains { $0.shown == firstID && $0.names == firstID }
        }) else {
            Issue.record("The first meeting's names never reached its transcript")
            return
        }

        shown.meeting = second

        guard await pump(view, timeout: readTimeout, until: {
            spy.calls.contains(secondID) && transcript.pairs.contains { $0.shown == secondID }
        }) else {
            Issue.record("The second meeting never rendered")
            gate.open()
            return
        }
        // The second read is held open, so every render in this window shows the second meeting before its names arrive.
        try await Task.sleep(for: .milliseconds(300))
        _ = await pump(view, timeout: 0.2, until: { false })
        gate.open()

        let stale = transcript.pairs.filter { $0.shown == secondID && $0.names == firstID }
        #expect(stale.isEmpty, "The second meeting's transcript got the first meeting's names model")
    }

    /// A finite meeting with no structured notes, so the notes pane falls back to the raw transcript.
    private func makeMeeting(in store: DictationStore, title: String, transcript: String) throws -> Int64 {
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

    /// One confirmed name, so the label resolves to that person at display time.
    private func nameSpeaker(
        _ name: String,
        identifier: String,
        meetingID: Int64,
        label: String,
        in store: DictationStore
    ) throws {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        let personID = try #require(matches.first { $0.displayName == name }?.personID)
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: label, personID: personID)
    }

    /// A meeting without structured notes defaults to its transcript, so a citation target is what
    /// opens the notes pane for it.
    private func openInNotesPane(_ meeting: MeetingRecord, in appState: AppState) {
        appState.meetingChatDocumentTarget = MeetingChatDocumentTarget(
            citation: MeetingChatCitation(
                sourceKey: "synthetic-title-\(meeting.id)",
                meetingID: meeting.id,
                title: meeting.title,
                startDate: meetingStart,
                kind: .title,
                excerpt: meeting.title,
                range: MeetingChatTextRange(location: 0, length: 0),
                revision: "synthetic"
            ),
            sessionID: UUID()
        )
    }

    private func makeController() throws -> (controller: MuesliController, store: DictationStore, directory: URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-detail-wiring-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: directory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: directory)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
        return (controller, store, directory)
    }

    /// Hosts a view in a borderless window that is never ordered on screen, the same way the render
    /// tests do. An ImageRenderer release tears nested hosted views down outside a SwiftUI update.
    private func hostDetail(
        showing shown: ShownMeeting,
        controller: MuesliController,
        loader: MeetingSpeakerNamesLoader?,
        probe: @escaping @MainActor (String) -> Void
    ) -> (host: NSView, window: NSWindow) {
        hostView(MeetingDetailHost(shown: shown, controller: controller, loader: loader, probe: probe))
    }

    private func hostView(_ detailHost: MeetingDetailHost) -> (host: NSView, window: NSWindow) {
        _ = NSApplication.shared
        let size = windowSize
        let host = NSHostingView(
            rootView: detailHost
                .frame(width: size.width, height: size.height, alignment: .topLeading)
        )
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        return (host, window)
    }

    /// Lays the hosted view out until the condition holds or the timeout passes, so tasks started by
    /// the view get the run loop time they need to run and render.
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
