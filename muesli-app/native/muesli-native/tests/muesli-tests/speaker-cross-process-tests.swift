// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Cross Process Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCLI
@testable import MuesliCore
@testable import MuesliNativeApp

/// A command-line write happens in another process than the open app. These tests prove the two
/// things that make it safe: the app learns of the change, and the write waits out a busy store.
@Suite("Speaker cross process", .serialized)
struct SpeakerCrossProcessTests {
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        func bump() { lock.lock(); value += 1; lock.unlock() }
        var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    }

    private final class Handle2: @unchecked Sendable {
        private let lock = NSLock()
        private var stored = false
        var value: Bool {
            get { lock.lock(); defer { lock.unlock() }; return stored }
            set { lock.lock(); stored = newValue; lock.unlock() }
        }
    }

    private final class Handle: @unchecked Sendable {
        private let lock = NSLock()
        private var db: OpaquePointer?

        func open(_ path: String) -> Bool { sqlite3_open(path, &db) == SQLITE_OK }
        func begin() -> Bool { sqlite3_exec(db, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK }
        /// Commits and closes once, whichever of the timer or the test body gets there first.
        func finish() {
            lock.lock(); defer { lock.unlock() }
            guard db != nil else { return }
            sqlite3_exec(db, "COMMIT", nil, nil, nil)
            sqlite3_close(db)
            db = nil
        }
    }

    private func waitFor(_ counter: Counter, atLeast target: Int, seconds: Double = 5) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if counter.count >= target { return true }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return counter.count >= target
    }

    @MainActor
    @Test("a change noticed from another process reaches the views of this one")
    func relayCarriesTheNoticeIntoTheApp() async throws {
        let local = NotificationCenter()
        let seen = Counter()
        let token = local.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in seen.bump() }
        defer { local.removeObserver(token) }
        let relay = SpeakerNameChangeRelay(local: local)
        defer { relay.stop() }

        SpeakerNameChanges.postAcrossProcesses()

        #expect(await waitFor(seen, atLeast: 1))
    }

    @MainActor
    @Test("a stopped relay passes nothing on while a running one still does")
    func stoppedRelayIsSilent() async throws {
        let stoppedLocal = NotificationCenter()
        let liveLocal = NotificationCenter()
        let stoppedSeen = Counter()
        let liveSeen = Counter()
        let stoppedToken = stoppedLocal.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in stoppedSeen.bump() }
        let liveToken = liveLocal.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in liveSeen.bump() }
        defer { stoppedLocal.removeObserver(stoppedToken); liveLocal.removeObserver(liveToken) }
        let stopped = SpeakerNameChangeRelay(local: stoppedLocal)
        let live = SpeakerNameChangeRelay(local: liveLocal)
        defer { live.stop() }
        stopped.stop()

        SpeakerNameChanges.postAcrossProcesses()

        // The running relay proves the notice was delivered on this bus, so the quiet of the stopped one is not a slow delivery.
        #expect(await waitFor(liveSeen, atLeast: 1))
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(stoppedSeen.count == 0)
    }

    @MainActor
    @Test("a relay that is dropped without a stop stops listening")
    func droppedRelayStopsListening() async throws {
        let local = NotificationCenter()
        let probe = NotificationCenter()
        let seen = Counter()
        let probeSeen = Counter()
        let token = local.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in seen.bump() }
        let probeToken = probe.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in probeSeen.bump() }
        defer { local.removeObserver(token); probe.removeObserver(probeToken) }
        var dropped: SpeakerNameChangeRelay? = SpeakerNameChangeRelay(local: local)
        let control = SpeakerNameChangeRelay(local: probe)
        defer { control.stop() }
        dropped = nil

        SpeakerNameChanges.postAcrossProcesses()

        #expect(await waitFor(probeSeen, atLeast: 1))
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(seen.count == 0)
        _ = dropped
    }

    @Test("the speaker model is never fetched unless the caller allowed it")
    func diarizerRefusesWithoutConsent() async throws {
        let diarize = NativeRecordingDiarizer.makeDiarize(allowDownload: false, cacheComplete: { false })
        await #expect(throws: NativeRecordingDiarizerError.modelNotCached) {
            _ = try await diarize(URL(fileURLWithPath: "/tmp/synthetic-recording.m4a"))
        }
    }

    @Test("a write waits for a store another connection holds and then lands")
    func writeWaitsOutABusyStore() async throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        let context = CLIContext(dbPath: fixture.url.path, supportDir: fixture.url.deletingLastPathComponent().path)

        let holder = Handle()
        #expect(holder.open(fixture.url.path))
        #expect(holder.begin())
        defer { holder.finish() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.2) { holder.finish() }

        let started = Date()
        let notified = Counter()
        let visibleAtNotice = Handle2()
        let payload = try SpeakerCLI.write(
            context: context,
            action: .assign,
            meetingID: meetingID,
            label: "Speaker 1",
            person: ada,
            route: nil,
            dryRun: false,
            notify: {
                notified.bump()
                // The running app reads through its own connection when the notice arrives.
                visibleAtNotice.value = ((try? fixture.store.speakerAssignments(meetingID: meetingID)) ?? []).contains { $0.personID == ada && $0.state == .applied }
            }
        )
        #expect(visibleAtNotice.value)

        #expect(Date().timeIntervalSince(started) >= 1.0)
        #expect(payload.changed)
        #expect(payload.after.personID == ada)
        #expect(notified.count == 1)
        let stored = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(stored.contains { $0.speakerLabel == "Speaker 1" && $0.personID == ada && $0.state == .applied })
    }

    private func countNotices(during body: () throws -> Void) async throws -> Int {
        let seen = Counter()
        let token = DistributedNotificationCenter.default().addObserver(
            forName: SpeakerNameChanges.crossProcessDidChange, object: nil, queue: nil
        ) { _ in seen.bump() }
        defer { DistributedNotificationCenter.default().removeObserver(token) }
        try body()
        try await Task.sleep(nanoseconds: 1_200_000_000)
        return seen.count
    }

    @Test("a write command tells the running app once, and a dry run tells it nothing")
    func commandAnnouncesTheChange() async throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        let location = ["--db-path", fixture.url.path, "--support-dir", fixture.url.deletingLastPathComponent().path]

        let dry = try await countNotices {
            var command = try SpeakersAssignCommand.parse(["\(meetingID)", "--label", "Speaker 1", "--person", ada, "--dry-run"] + location)
            try command.run()
        }
        #expect(dry == 0)
        #expect(try fixture.store.speakerAssignments(meetingID: meetingID).isEmpty)

        let written = try await countNotices {
            var command = try SpeakersAssignCommand.parse(["\(meetingID)", "--label", "Speaker 1", "--person", ada] + location)
            try command.run()
        }
        #expect(written == 1)
        #expect(try fixture.store.speakerAssignments(meetingID: meetingID).contains { $0.personID == ada })
    }
}
