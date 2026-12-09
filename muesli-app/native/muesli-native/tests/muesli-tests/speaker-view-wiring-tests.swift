// ───────────────────────────────────────────────────────────────
// MODULE: Speaker View Wiring Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

private let wiringTranscript = [
    "[00:00:01] Speaker 1: synthetic line one",
    "[00:00:05] Speaker 2: synthetic line two",
].joined(separator: "\n")

/// One call an open sources list made to its follow closure.
@MainActor
private final class FollowCalls {
    struct Call {
        let sourceKeys: [String]
        let databaseURL: URL
    }

    private(set) var calls: [Call] = []

    func record(_ citations: [MeetingChatCitation], databaseURL: URL) {
        calls.append(Call(sourceKeys: citations.map(\.sourceKey), databaseURL: databaseURL))
    }
}

/// Records the undo of a cancelled run, which starts on a detached task.
private final class UndoCalls: @unchecked Sendable {
    private let lock = NSLock()
    private var ran = false

    func markRan() {
        lock.lock()
        ran = true
        lock.unlock()
    }

    var hasRun: Bool {
        lock.lock()
        defer { lock.unlock() }
        return ran
    }
}

/// Shows and hides a hosted sheet the way a page does.
@MainActor
@Observable
private final class SheetPresentation {
    var isShown = true
}

private struct BackfillSheetHost: View {
    let model: SpeakerBackfillReviewModel
    let presentation: SheetPresentation

    var body: some View {
        if presentation.isShown {
            SpeakerBackfillReviewView(model: model)
        }
    }
}

@MainActor
@Suite("Speaker view wiring", .serialized)
struct SpeakerViewWiringTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeSupportDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-view-wiring-\(UUID().uuidString)", isDirectory: true)
    }

    /// Two passages of one synthetic meeting, which an open sources list can follow.
    private func makeCitations() throws -> (databaseURL: URL, citations: [MeetingChatCitation]) {
        let root = makeSupportDirectory()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let databaseURL = root.appendingPathComponent("muesli.db")
        let store = DictationStore(databaseURL: databaseURL)
        try store.migrateIfNeeded()
        let meetingID = try store.insertMeeting(
            title: "Synthetic review",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: wiringTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let citations: [MeetingChatCitation] = wiringTranscript.split(separator: "\n").enumerated().map { index, line in
            let excerpt = String(line)
            return MeetingChatCitation(
                sourceKey: "\(index + 1)",
                meetingID: meetingID,
                title: "Synthetic review",
                startDate: meetingStart,
                kind: .transcript,
                excerpt: excerpt,
                range: MeetingChatTextRange(location: 0, length: excerpt.count),
                timestamp: "00:00:0\(index + 1)",
                revision: "1"
            )
        }
        return (databaseURL: databaseURL, citations: citations)
    }

    /// One completed meeting with a kept recording, so the review counts it as a candidate.
    private func makeBackfillController() throws -> MuesliController {
        let root = makeSupportDirectory()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let recordingURL = root.appendingPathComponent("synthetic-recording.m4a")
        try Data("synthetic audio".utf8).write(to: recordingURL)
        _ = try store.insertMeeting(
            title: "Backfill meeting",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(80),
            rawTranscript: "[10:00:00] Speaker 1: synthetic line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingURL.path
        )
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
        return controller
    }

    /// Lays the hosted window out until the effect shows up, or the 30 second deadline ends.
    private func waitUntil(pumping host: NSView, _ condition: @MainActor () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        host.layoutSubtreeIfNeeded()
        return condition()
    }

    @Test("the open sources list follows speaker names")
    func openSourcesListFollowsSpeakerNames() async throws {
        _ = NSApplication.shared
        let fixture = try makeCitations()
        let follow = FollowCalls()
        let size = NSSize(width: 480, height: 360)
        let host = NSHostingView(
            rootView: MeetingChatSourcesView(
                citations: fixture.citations,
                databaseURL: fixture.databaseURL,
                onSelect: { _ in },
                initiallyExpanded: true,
                follow: { citations, databaseURL, apply in
                    follow.record(citations, databaseURL: databaseURL)
                    apply([:])
                }
            )
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        )
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        // Other suites switch the app-wide appearance while this one runs, so the window keeps its own.
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        defer { window.contentView = nil }

        #expect(
            await waitUntil(pumping: host) { !follow.calls.isEmpty },
            "The open list never followed its citations"
        )
        #expect(follow.calls.count == 1)
        let call = try #require(follow.calls.first)
        #expect(call.sourceKeys == fixture.citations.map(\.sourceKey))
        #expect(call.databaseURL == fixture.databaseURL)
    }

    @Test("closing the backfill sheet cancels its run")
    func closingTheBackfillSheetCancelsItsRun() async throws {
        _ = NSApplication.shared
        let controller = try makeBackfillController()
        let undo = UndoCalls()
        let model = SpeakerBackfillReviewModel(
            controller: controller,
            cancelUndo: { run, _ in
                run.cancel()
                undo.markRan()
            },
            diarize: { _ in
                try await Task.sleep(for: .seconds(60))
                return (segments: [], prints: [:])
            }
        )
        let presentation = SheetPresentation()
        let size = NSSize(width: 560, height: 420)
        let host = NSHostingView(
            rootView: BackfillSheetHost(model: model, presentation: presentation)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
        )
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        defer { window.contentView = nil }

        let counted = await waitUntil(pumping: host) { model.candidateCount == 1 }
        try #require(counted, "The hosted review never counted the seeded meeting")
        try #require(model.canStart, "The hosted review could not start on the seeded meeting")

        model.start()
        presentation.isShown = false

        #expect(
            await waitUntil(pumping: host) { undo.hasRun },
            "Closing the sheet left the run in flight"
        )
    }
}
