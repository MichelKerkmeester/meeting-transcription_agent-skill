// ───────────────────────────────────────────────────────────────
// MODULE: Speaker View Render Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

/// Renders the People page and the speaker views in a real window, so a view that
/// cannot build its body or traps while it loads fails the gate.
@MainActor
@Suite("Speaker view rendering", .serialized)
struct SpeakerViewRenderTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeSupportDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-render-\(UUID().uuidString)", isDirectory: true)
    }

    private func makeController() throws -> MuesliController {
        let supportDirectory = makeSupportDirectory()
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        return MuesliController(
            runtime: RuntimePaths(
                repoRoot: FileManager.default.temporaryDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: supportDirectory)
        )
    }

    /// One person with one confirmed synthetic voice, so the page has a row to show.
    private func seedPersonWithVoice(in store: DictationStore) throws -> String {
        let meetingID = try store.insertMeeting(
            title: "synthetic-meeting",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: nil
        )
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:person-a",
                displayName: "person-a",
                emailAddress: nil
            )
        )
        let personID = try #require(try store.searchMeetingPeople(query: "person-a").first?.personID)
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: [Float](repeating: 0.1, count: SpeakerVoiceprintModel.dimension),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12,
                sampleStart: 5,
                sampleEnd: 17
            )
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        return personID
    }

    @Test("The People page renders the same pixels for the same empty store")
    func peoplePageRendersEmpty() async throws {
        let first = try makeController()
        let second = try makeController()
        let size = NSSize(width: 800, height: 700)
        let firstImage = await renderInWindow(PeopleView(appState: first.appState, controller: first), size: size)
        let secondImage = await renderInWindow(PeopleView(appState: second.appState, controller: second), size: size)
        let image = try #require(firstImage)
        #expect(image.size == size)
        #expect(!isBlank(image))
        // Equal pixels for equal stores is what makes the stored-voice test below meaningful.
        #expect(pixels(image) == secondImage.flatMap(pixels))
    }

    @Test("The People page draws a stored voice")
    func peoplePageListsStoredVoice() async throws {
        let empty = try makeController()
        let seeded = try makeController()
        _ = try seedPersonWithVoice(in: seeded.speakerIdentityStore)
        let size = NSSize(width: 800, height: 700)
        let emptyImage = try #require(
            await renderInWindow(PeopleView(appState: empty.appState, controller: empty), size: size)
        )
        let seededImage = try #require(
            await renderInWindow(PeopleView(appState: seeded.appState, controller: seeded), size: size)
        )
        #expect(!isBlank(seededImage))
        #expect(pixels(seededImage) != pixels(emptyImage))
    }

    @Test("The voice detail renders a person without samples")
    func personVoiceDetailRenders() async throws {
        let controller = try makeController()
        let model = PeopleViewModel(controller: controller)
        let person = PersonWithVoice(
            personID: "person-a",
            displayName: "person-a",
            sampleCount: 0,
            lastHeardAt: meetingStart
        )
        let size = NSSize(width: 700, height: 500)
        let image = try #require(
            await renderInWindow(PersonVoiceDetailView(person: person, model: model, onBack: {}), size: size)
        )
        #expect(image.size == size)
        #expect(!isBlank(image))
    }

    @Test("The speaker picker draws a stored person after its search")
    func speakerAssignmentPickerRenders() async throws {
        let empty = try makeController()
        let seeded = try makeController()
        _ = try seedPersonWithVoice(in: seeded.speakerIdentityStore)
        func picker(_ controller: MuesliController) -> MeetingSpeakerAssignmentView {
            MeetingSpeakerAssignmentView(
                label: "Speaker 1",
                currentPersonID: nil,
                databaseURL: controller.speakerIdentityStore.resolvedDatabaseURL,
                onChoose: { _ in },
                onCancel: {}
            )
        }
        let size = NSSize(width: 300, height: 380)
        // The picker waits 200 ms before its search, so every render settles well past it.
        // Each picture must repeat, so a seeded picture that differs shows the person and not noise.
        let emptyImage = try #require(await repeatablePicture("empty-picker") {
            await renderInWindow(picker(empty), size: size, settleMilliseconds: 600)
        })
        let seededImage = try #require(await repeatablePicture("seeded-picker") {
            await renderInWindow(picker(seeded), size: size, settleMilliseconds: 600)
        })
        #expect(emptyImage.size == size)
        #expect(!isBlank(emptyImage))
        #expect(pixels(seededImage) != pixels(emptyImage))
    }

    @Test("The backfill review renders its idle state")
    func backfillReviewRenders() async throws {
        let controller = try makeController()
        let size = NSSize(width: 560, height: 420)
        let image = try #require(await renderInWindow(SpeakerBackfillReviewView(controller: controller), size: size))
        #expect(image.size == size)
        #expect(!isBlank(image))
    }

    /// Renders until two pictures in a row are equal, at most three times, and returns that picture.
    /// A suite running beside this one has once changed a single render in a full gate, for a
    /// cause no probe has reproduced, so one odd picture is retried. When no two agree, every
    /// picture is written to a temporary folder that the recorded issue names.
    private func repeatablePicture(
        _ name: String,
        render: () async -> NSBitmapImageRep?
    ) async -> NSBitmapImageRep? {
        var pictures: [NSBitmapImageRep] = []
        for _ in 0..<3 {
            guard let next = await render() else { continue }
            if let last = pictures.last, pixels(last) == pixels(next) { return next }
            pictures.append(next)
        }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-render-\(name)-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (index, picture) in pictures.enumerated() {
            try? pixels(picture)?.write(to: folder.appendingPathComponent("\(index + 1).png"))
        }
        Issue.record("No two renders in a row of \(name) drew the same picture. Pictures: \(folder.path)")
        return nil
    }

    /// Hosts a view in a borderless window, lets its tasks settle, and returns a bitmap of it.
    /// The window is emptied before it returns, so AppKit tears the hosted graph down. An
    /// ImageRenderer release tears down nested hosted views outside a SwiftUI update and traps.
    private func renderInWindow<Content: View>(
        _ content: Content,
        size: NSSize,
        settleMilliseconds: Int = 200
    ) async -> NSBitmapImageRep? {
        _ = NSApplication.shared
        // A fixed frame keeps the hosting view from resizing the window to the view's own size.
        let host = NSHostingView(rootView: content.frame(width: size.width, height: size.height, alignment: .topLeading))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        // Other suites switch the app-wide appearance while this one runs, so the window keeps its own.
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        defer { window.contentView = nil }
        for _ in 0..<max(1, settleMilliseconds / 20) {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(20))
        }
        // A cold process can still be loading fonts or data after the settle, so a picture counts
        // only once the next capture draws the same pixels.
        var previous = capture(host)
        for _ in 0..<50 {
            try? await Task.sleep(for: .milliseconds(100))
            let next = capture(host)
            if let next, let previous, pixels(next) == pixels(previous) { return next }
            previous = next
        }
        return previous
    }

    private func capture(_ host: NSView) -> NSBitmapImageRep? {
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    private func pixels(_ bitmap: NSBitmapImageRep) -> Data? {
        bitmap.representation(using: .png, properties: [:])
    }

    /// A view that drew nothing but its background has one color in every sampled pixel.
    private func isBlank(_ bitmap: NSBitmapImageRep) -> Bool {
        let first = bitmap.colorAt(x: 0, y: 0)
        for y in stride(from: 0, to: bitmap.pixelsHigh, by: 4) {
            for x in stride(from: 0, to: bitmap.pixelsWide, by: 4) where bitmap.colorAt(x: x, y: y) != first {
                return false
            }
        }
        return true
    }
}
