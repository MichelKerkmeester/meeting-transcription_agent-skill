// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Cross Process Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCLI
@testable import MuesliCore
@testable import MuesliNativeApp

private final class SpeakerCrossProcessTestBundle: NSObject {}

/// A command-line write happens in another process than the open app. These tests prove the two
/// things that make it safe: the app learns of the change, and the write waits out a busy store.
@Suite("Speaker cross process", .serialized)
struct SpeakerCrossProcessTests {
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        private var waiter: CheckedContinuation<Void, Never>?
        private var round = 0

        func bump() {
            lock.lock()
            value += 1
            let woken = waiter
            waiter = nil
            lock.unlock()
            woken?.resume()
        }

        var count: Int { lock.lock(); defer { lock.unlock() }; return value }

        /// Returns as soon as a bump lands or once `nanoseconds` passed, so a waiter wakes on the
        /// delivery itself instead of on a polling tick.
        func wait(forAtLeast target: Int, upTo nanoseconds: UInt64) async {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                lock.lock()
                if value >= target {
                    lock.unlock()
                    continuation.resume()
                    return
                }
                round += 1
                let mine = round
                waiter = continuation
                lock.unlock()
                DispatchQueue.global().asyncAfter(deadline: .now() + .nanoseconds(Int(nanoseconds))) { [self] in
                    lock.lock()
                    // A timer from an earlier round must not wake the waiter of a later one.
                    let expired = round == mine ? waiter : nil
                    if expired != nil { waiter = nil }
                    lock.unlock()
                    expired?.resume()
                }
            }
        }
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
        private var released: TimeInterval?

        func open(_ path: String) -> Bool { sqlite3_open(path, &db) == SQLITE_OK }
        func begin() -> Bool { sqlite3_exec(db, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK }
        /// Commits and closes once, whichever of the timer or the test body gets there first.
        func finish() {
            lock.lock(); defer { lock.unlock() }
            guard db != nil else { return }
            // Taken before the commit, since another connection can write as soon as the commit lets
            // the lock go, possibly before this thread runs again: no write can finish before it.
            let committing = ProcessInfo.processInfo.systemUptime
            if sqlite3_exec(db, "COMMIT", nil, nil, nil) == SQLITE_OK { released = committing }
            sqlite3_close(db)
            db = nil
        }

        /// The uptime at which a successful commit began to let the lock go, nil until one did.
        var releasedAt: TimeInterval? { lock.lock(); defer { lock.unlock() }; return released }
    }

    // A wall-clock deadline cannot tell a relay that dropped the notice from a run in which another
    // suite held the main actor (the relay delivers on the main queue) or the notification server was
    // slow, and a single post sent before the server finished registering a new observer is lost
    // outright. So the wait wakes on the delivery itself, the notice is posted again every few rounds
    // until it lands, and the only bound is a hang guard counted in rounds in which the main queue was
    // free, which time spent held by other suites does not use up.
    private static let roundNanoseconds: UInt64 = 100_000_000
    private static let roundsPerPost = 5
    private static let freeRoundLimit = 100
    private static let drainQuietRounds = 3
    /// A round that resumed this much later than its timer was spent waiting for the main queue or a
    /// CPU, so it does not count toward the hang guard.
    private static let heldRoundSlack = 0.25

    /// Waits one round for `counter` to reach `target` and says whether the main queue was free in it.
    @MainActor
    private func waitOneRound(_ counter: Counter, atLeast target: Int) async -> Bool {
        let started = ProcessInfo.processInfo.systemUptime
        await counter.wait(forAtLeast: target, upTo: Self.roundNanoseconds)
        let roundSeconds = Double(Self.roundNanoseconds) / 1_000_000_000
        return ProcessInfo.processInfo.systemUptime - started < roundSeconds + Self.heldRoundSlack
    }

    /// Posts the cross-process notice, again every few rounds, until `delivered` shows the relay under
    /// test passed one on, then drains until this process's probe has seen no new notice for a few
    /// free rounds in a row, so a late copy of one of these posts cannot spill into a count read
    /// afterwards. The drain cannot wait for every post to arrive: one sent before the server finished
    /// registering an observer is lost outright, never late. False means the main queue was free for
    /// the whole hang guard and still no notice came through, or the probe never went quiet within it.
    /// The probe counts every notice of this name, and the bus is shared, so a post from another
    /// process can keep it from going quiet or land after the drain: the quiet proves only that none
    /// of this process's posts was still on its way.
    @MainActor
    private func postUntilDelivered(_ delivered: Counter) async -> Bool {
        let received = Counter()
        let probe = DistributedNotificationCenter.default().addObserver(
            forName: SpeakerNameChanges.crossProcessDidChange, object: nil, queue: nil
        ) { _ in received.bump() }
        defer { DistributedNotificationCenter.default().removeObserver(probe) }

        var rounds = 0
        var freeRounds = 0
        while delivered.count < 1 && freeRounds < Self.freeRoundLimit {
            if rounds % Self.roundsPerPost == 0 { SpeakerNameChanges.postAcrossProcesses() }
            rounds += 1
            if await waitOneRound(delivered, atLeast: 1) { freeRounds += 1 }
        }
        guard delivered.count >= 1 else { return false }

        // A round woken by a new notice restarts the quiet count, and a round spent held by other
        // work neither adds to it nor uses up the hang guard.
        var seen = received.count
        var quietRounds = 0
        var drainRounds = 0
        while quietRounds < Self.drainQuietRounds && drainRounds < Self.freeRoundLimit {
            let free = await waitOneRound(received, atLeast: seen + 1)
            if received.count != seen {
                seen = received.count
                quietRounds = 0
            } else if free {
                quietRounds += 1
            }
            if free { drainRounds += 1 }
        }
        return quietRounds >= Self.drainQuietRounds
    }

    /// Lets every relay delivery already queued on the main queue run before a silence is judged.
    @MainActor
    private func settleMainQueue() async throws {
        try await Task.sleep(nanoseconds: 300_000_000)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// Waits until `counter` reaches `target`, bounded only by the hang guard of free rounds.
    @MainActor
    private func waitForDelivery(_ counter: Counter, atLeast target: Int) async -> Bool {
        var freeRounds = 0
        while counter.count < target && freeRounds < Self.freeRoundLimit {
            if await waitOneRound(counter, atLeast: target) { freeRounds += 1 }
        }
        return counter.count >= target
    }

    /// Runs the built `muesli-cli` as a process of its own, as an agent does, and returns once it has
    /// exited. The child never sees the store variables of the environment and is always given a
    /// temporary store, so nothing reaches the operator's library. Its output goes to files rather than
    /// pipes, and its end is awaited through the termination handler, so no thread is blocked.
    private func runCLI(_ arguments: [String], dbPath: String, supportDir: URL) async throws -> (code: Int32, stdout: String, stderr: String) {
        let directory = Bundle(for: SpeakerCrossProcessTestBundle.self).bundleURL.deletingLastPathComponent()
        let binary = directory.appendingPathComponent("muesli-cli")
        try #require(FileManager.default.isExecutableFile(atPath: binary.path))
        let outURL = supportDir.appendingPathComponent("cli-stdout.txt")
        let errURL = supportDir.appendingPathComponent("cli-stderr.txt")
        FileManager.default.createFile(atPath: outURL.path, contents: nil)
        FileManager.default.createFile(atPath: errURL.path, contents: nil)
        let output = try FileHandle(forWritingTo: outURL)
        let errors = try FileHandle(forWritingTo: errURL)
        defer { try? output.close(); try? errors.close() }

        let process = Process()
        process.executableURL = binary
        process.arguments = ["speakers"] + arguments + ["--db-path", dbPath, "--support-dir", supportDir.path]
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "MUESLI_DB_PATH"); env.removeValue(forKey: "MUESLI_SUPPORT_DIR")
        process.environment = env
        process.standardOutput = output
        process.standardError = errors
        let code: Int32 = try await withCheckedThrowingContinuation { continuation in
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch { continuation.resume(throwing: error) }
        }
        return (code, try String(contentsOf: outURL, encoding: .utf8), try String(contentsOf: errURL, encoding: .utf8))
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

        #expect(await postUntilDelivered(seen))
    }

    /// A distributed center that keeps the observers added to it instead of registering them with the
    /// session's notification server, so a test can hand a relay the notice without a post on the bus
    /// every process of the session shares.
    private final class CapturingDistributedCenter: DistributedNotificationCenter, @unchecked Sendable {
        private(set) var observers: [(name: NSNotification.Name?, block: @Sendable (Notification) -> Void)] = []

        override func addObserver(
            forName name: NSNotification.Name?,
            object obj: Any?,
            queue: OperationQueue?,
            using block: @escaping @Sendable (Notification) -> Void
        ) -> any NSObjectProtocol {
            observers.append((name, block))
            return NSObject()
        }

        override func removeObserver(_ observer: Any) {}
    }

    @MainActor
    @Test("a relay built without a local center passes the notice on to the default center the app's views listen on")
    func relayDefaultsToTheDefaultCenter() throws {
        let distributed = CapturingDistributedCenter()
        let relay = SpeakerNameChangeRelay(distributed: distributed)
        defer { relay.stop() }
        let observer = try #require(distributed.observers.first)
        #expect(distributed.observers.count == 1)
        #expect(observer.name == SpeakerNameChanges.crossProcessDidChange)

        let delivering = Handle2()
        let seen = Counter()
        // A store write in another suite posts the same name on the default center from its own thread.
        // An observer without a queue runs on the posting thread, so only a post made on this thread
        // while the relay's observer runs is counted.
        let token = NotificationCenter.default.addObserver(forName: SpeakerNameChanges.didChange, object: nil, queue: nil) { _ in
            if Thread.isMainThread && delivering.value { seen.bump() }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        delivering.value = true
        observer.block(Notification(name: SpeakerNameChanges.crossProcessDidChange))
        delivering.value = false

        #expect(seen.count == 1)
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

        // The running relay proves the notice was delivered on this bus, and the helper drained until
        // no post of this process was still on its way, so the quiet of the stopped one is not a slow
        // delivery.
        #expect(await postUntilDelivered(liveSeen))
        try await settleMainQueue()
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

        #expect(await postUntilDelivered(probeSeen))
        try await settleMainQueue()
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

        let started = ProcessInfo.processInfo.systemUptime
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
        let finished = ProcessInfo.processInfo.systemUptime
        #expect(visibleAtNotice.value)

        // Order, not a duration: the holder let the lock go only after the write had begun, and the
        // write finished only after that, so it waited out the holder however the scheduler stalled.
        let released = try #require(holder.releasedAt)
        #expect(released >= started)
        #expect(finished >= released)
        #expect(payload.changed)
        #expect(payload.after.personID == ada)
        #expect(notified.count == 1)
        let stored = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(stored.contains { $0.speakerLabel == "Speaker 1" && $0.personID == ada && $0.state == .applied })
    }

    @MainActor
    @Test("a write by a command-line process that then exits reaches this process")
    func childProcessWriteAnnouncesTheChange() async throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        let support = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-speaker-xproc-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: support) }

        let seen = Counter()
        let token = DistributedNotificationCenter.default().addObserver(
            forName: SpeakerNameChanges.crossProcessDidChange, object: nil, queue: nil
        ) { _ in seen.bump() }
        defer { DistributedNotificationCenter.default().removeObserver(token) }
        // A notice sent before the notification server finished registering an observer is lost, so
        // the observer first proves it is live with posts of this process. The helper then drains until
        // the bus went quiet, so none of them still in flight can land after the baseline and stand in
        // for the child's notice. A post from elsewhere on the shared bus still can, as the note below
        // says.
        #expect(await postUntilDelivered(seen))
        let baseline = seen.count

        // The child writes, posts and exits. A notice it only queued, for a run loop that an exiting
        // command never turns, would be lost here though an in-process run would still deliver it.
        let result = try await runCLI(["assign", "\(meetingID)", "--label", "Speaker 1", "--person", ada], dbPath: fixture.url.path, supportDir: support)
        #expect(result.code == 0, "stdout \(result.stdout), stderr \(result.stderr)")
        #expect(try fixture.store.speakerAssignments(meetingID: meetingID).contains {
            $0.speakerLabel == "Speaker 1" && $0.personID == ada && $0.state == .applied
        })
        #expect(await waitForDelivery(seen, atLeast: baseline + 1))
    }

    // The distributed bus is shared by every process of the session and every suite of this test run,
    // and the notice carries nothing that names its sender, so a count read off the bus can be raised
    // at any moment by a post from elsewhere: no window on it can prove "exactly once" or "never". The
    // exact counts are therefore read from the notify closure the write path is handed, which nothing
    // but this call can run. The test above proves the command hands it a post that reaches another
    // process.
    @Test("a write tells the running app once, and a dry run tells it nothing")
    func writeAnnouncesTheChangeOnce() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        let context = CLIContext(dbPath: fixture.url.path, supportDir: fixture.url.deletingLastPathComponent().path)
        var dryContext = context
        // The command opens a dry run's store read-only, so the test does too.
        dryContext.readOnly = true

        let dry = Counter()
        let predicted = try SpeakerCLI.write(
            context: dryContext, action: .assign, meetingID: meetingID, label: "Speaker 1", person: ada,
            route: nil, dryRun: true, notify: { dry.bump() }
        )
        #expect(dry.count == 0)
        #expect(predicted.dryRun)
        #expect(predicted.after.personID == ada)
        #expect(try fixture.store.speakerAssignments(meetingID: meetingID).isEmpty)

        let written = Counter()
        let payload = try SpeakerCLI.write(
            context: context, action: .assign, meetingID: meetingID, label: "Speaker 1", person: ada,
            route: nil, dryRun: false, notify: { written.bump() }
        )
        #expect(written.count == 1)
        #expect(payload.changed)
        #expect(try fixture.store.speakerAssignments(meetingID: meetingID).contains { $0.personID == ada && $0.state == .applied })
    }
}
