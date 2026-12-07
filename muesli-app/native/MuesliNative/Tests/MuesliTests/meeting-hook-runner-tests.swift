// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Hook Runner Tests
// ───────────────────────────────────────────────────────────────
import Darwin
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("MeetingHookRunner")
struct MeetingHookRunnerTests {

    @Test("disabled hook is a no-op")
    func disabledHookIsNoOp() async throws {
        let directory = makeTemporaryDirectory()
        let runner = MeetingHookRunner(supportDirectory: directory)
        let event = makeEvent(id: 101)

        await Task.detached {
            runner.executeIfConfigured(event: event, config: AppConfig())
        }.value

        #expect(FileManager.default.fileExists(atPath: runner.logURL.path) == false)
    }

    @Test("empty path logs a skipped entry")
    func emptyPathLogsSkippedEntry() async throws {
        let directory = makeTemporaryDirectory()
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 102), config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("skipped: hook enabled but no executable path configured"))
    }

    @Test("valid executable receives stdin payload")
    func validExecutableReceivesPayload() async throws {
        let directory = makeTemporaryDirectory()
        let outputURL = directory.appendingPathComponent("payload.json")
        let scriptURL = try makeScript(
            directory: directory,
            name: "capture-payload.sh",
            body: """
            #!/bin/sh
            cat > "\(outputURL.path)"
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 125), config: config)
        }.value

        let payload = try String(contentsOf: outputURL, encoding: .utf8)
        #expect(payload.contains("\"event\":\"meeting.completed\""))
        #expect(payload.contains("\"id\":125"))
    }

    @Test("timeout kills long running executable and logs timeout")
    func timeoutLogsAndTerminatesProcess() async throws {
        let directory = makeTemporaryDirectory()
        let scriptURL = try makeScript(
            directory: directory,
            name: "sleep-forever.sh",
            body: """
            #!/bin/sh
            sleep 10
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 1

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 201), config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("timed out: id=201"))
    }

    @Test("non-zero exit logs failure")
    func nonZeroExitLogsFailure() async throws {
        let directory = makeTemporaryDirectory()
        let scriptURL = try makeScript(
            directory: directory,
            name: "fail.sh",
            body: """
            #!/bin/sh
            echo "hook stderr" >&2
            exit 7
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 301), config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("failed: id=301"))
        #expect(log.contains("exit=7"))
        #expect(log.contains("stderr=hook stderr"))
    }

    @Test("non-zero exit logs the reported status")
    func nonZeroExitLogsReportedStatus() async throws {
        let directory = makeTemporaryDirectory()
        let scriptURL = try makeScript(
            directory: directory,
            name: "exit-three.sh",
            body: """
            #!/bin/sh
            exit 3
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 401), config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("failed: id=401"))
        #expect(log.contains("exit=3"))
    }

    @Test("signal-killed hook logs the signal")
    func signalKilledHookLogsReason() async throws {
        let directory = makeTemporaryDirectory()
        let scriptURL = try makeScript(
            directory: directory,
            name: "kill-self.sh",
            body: """
            #!/bin/sh
            kill -9 $$
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 402), config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("failed: id=402"))
        #expect(log.contains("signal=9"))
        #expect(log.contains("exit=") == false)
    }

    @Test("log rotates past one megabyte")
    func logRotatesPastOneMegabyte() async throws {
        let directory = makeTemporaryDirectory()
        let runner = MeetingHookRunner(supportDirectory: directory)
        try Data(repeating: 0x61, count: 1_048_577).write(to: runner.logURL)
        var config = AppConfig()
        config.meetingHookEnabled = true

        await Task.detached {
            runner.executeIfConfigured(event: makeEvent(id: 400), config: config)
        }.value

        let rotatedURL = directory.appendingPathComponent("meeting-hook.log.1")
        #expect(FileManager.default.fileExists(atPath: rotatedURL.path))
        let rotatedData = try Data(contentsOf: rotatedURL)
        #expect(rotatedData.count == 1_048_577)

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        let lines = log.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count == 1)
        #expect(lines.first?.contains("skipped") == true)
    }

    @Test("payload carries meeting details")
    func payloadCarriesMeetingDetails() async throws {
        let directory = makeTemporaryDirectory()
        let outputURL = directory.appendingPathComponent("payload.json")
        let scriptURL = try makeScript(
            directory: directory,
            name: "capture-details.sh",
            body: """
            #!/bin/sh
            cat > "\(outputURL.path)"
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5
        let event = MeetingHookEvent(
            schemaVersion: 1,
            event: "meeting.completed",
            kind: "meeting",
            id: 403,
            completedAt: "2026-04-24T12:34:56Z",
            title: "Weekly sync",
            startedAt: "2026-04-24T11:00:00Z",
            durationSeconds: 3296.5,
            source: "meeting"
        )

        await Task.detached {
            runner.executeIfConfigured(event: event, config: config)
        }.value

        let data = try Data(contentsOf: outputURL)
        let decoded = try JSONDecoder().decode(MeetingHookEvent.self, from: data)
        #expect(decoded == event)
        #expect(decoded.schemaVersion == 1)
    }

    @Test("log omits the meeting title")
    func logOmitsMeetingTitle() async throws {
        let directory = makeTemporaryDirectory()
        let successScriptURL = try makeScript(
            directory: directory,
            name: "succeed.sh",
            body: """
            #!/bin/sh
            exit 0
            """
        )
        let failureScriptURL = try makeScript(
            directory: directory,
            name: "fail-loudly.sh",
            body: """
            #!/bin/sh
            echo boom >&2
            exit 1
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = successScriptURL.path
        config.meetingHookTimeoutSeconds = 5
        let event = MeetingHookEvent(
            schemaVersion: 1,
            event: "meeting.completed",
            kind: "meeting",
            id: 404,
            completedAt: "2026-04-24T12:34:56Z",
            title: "Secret plan"
        )

        await Task.detached {
            runner.executeIfConfigured(event: event, config: config)
        }.value

        config.meetingHookPath = failureScriptURL.path

        await Task.detached {
            runner.executeIfConfigured(event: event, config: config)
        }.value

        let log = try String(contentsOf: runner.logURL, encoding: .utf8)
        #expect(log.contains("Secret plan") == false)
        #expect(log.contains("completed: id=404"))
        #expect(log.contains("failed: id=404"))
    }

    @Test("a background child does not hold the outcome line back")
    func backgroundChildDoesNotBlockTheOutcomeLine() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let childURL = directory.appendingPathComponent("child.pid")
        let scriptURL = try makeScript(
            directory: directory,
            name: "leaves-a-child.sh",
            body: """
            #!/bin/sh
            sleep 30 &
            echo $! > "\(childURL.path)"
            exit 0
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5
        var children: [pid_t] = []
        defer { killIfRunning(children) }

        let dispatched = dispatchHook(
            runner: runner,
            event: makeEvent(id: 501),
            config: config,
            deadline: 3
        )
        children = waitForProcessIdentifiers(in: childURL, count: 1, deadline: 2)

        let log = (try? String(contentsOf: runner.logURL, encoding: .utf8)) ?? ""
        #expect(dispatched)
        #expect(log.contains("completed: id=501"))
        #expect(log.contains("exit=0"))
    }

    @Test("a timeout kills the hook and the child that ignores the signal")
    func timeoutKillsTheHookProcessGroup() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let identifiersURL = directory.appendingPathComponent("pids.txt")
        let scriptURL = try makeScript(
            directory: directory,
            name: "stubborn-child.sh",
            body: """
            #!/bin/sh
            (trap '' TERM; sleep 30) &
            echo $$ > "\(identifiersURL.path)"
            echo $! >> "\(identifiersURL.path)"
            wait
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 1
        var identifiers: [pid_t] = []
        defer { killIfRunning(identifiers) }

        let dispatched = dispatchHook(
            runner: runner,
            event: makeEvent(id: 502),
            config: config,
            deadline: 5
        )
        identifiers = waitForProcessIdentifiers(in: identifiersURL, count: 2, deadline: 2)

        let log = (try? String(contentsOf: runner.logURL, encoding: .utf8)) ?? ""
        #expect(dispatched)
        #expect(log.contains("timed out: id=502"))
        #expect(waitForExit(of: identifiers, deadline: 2))
    }

    @Test("the kill target is the group only when the hook leads it")
    func groupKillTargetsOnlyAGroupTheHookLeads() {
        #expect(MeetingHookRunner.groupKillTarget(pid: 500, processGroup: 500) == -500)
        #expect(MeetingHookRunner.groupKillTarget(pid: 500, processGroup: 77) == 500)
        #expect(MeetingHookRunner.groupKillTarget(pid: 1, processGroup: 1) == 1)
        #expect(MeetingHookRunner.groupKillTarget(pid: 0, processGroup: 0) == 0)
    }

    @Test("a hook that ignores stdin still hits the timeout")
    func hookThatNeverReadsStdinStillTimesOut() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let identifierURL = directory.appendingPathComponent("hook.pid")
        let scriptURL = try makeScript(
            directory: directory,
            name: "ignores-stdin.sh",
            body: """
            #!/bin/sh
            echo $$ > "\(identifierURL.path)"
            exec sleep 30
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 1
        var identifiers: [pid_t] = []
        defer { killIfRunning(identifiers) }
        var event = makeEvent(id: 504)
        event.title = String(repeating: "a", count: 300_000)

        let dispatched = dispatchHook(runner: runner, event: event, config: config, deadline: 5)
        identifiers = waitForProcessIdentifiers(in: identifierURL, count: 1, deadline: 2)

        let log = (try? String(contentsOf: runner.logURL, encoding: .utf8)) ?? ""
        #expect(dispatched)
        #expect(log.contains("timed out: id=504"))
    }

    @Test("closing stdin early does not hide the exit status")
    func hookThatClosesStdinStillLogsItsExitStatus() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let identifierURL = directory.appendingPathComponent("hook.pid")
        let scriptURL = try makeScript(
            directory: directory,
            name: "closes-stdin.sh",
            body: """
            #!/bin/sh
            echo $$ > "\(identifierURL.path)"
            exec 0<&-
            sleep 1
            exit 3
            """
        )
        let runner = MeetingHookRunner(supportDirectory: directory)
        var config = AppConfig()
        config.meetingHookEnabled = true
        config.meetingHookPath = scriptURL.path
        config.meetingHookTimeoutSeconds = 5
        var identifiers: [pid_t] = []
        defer { killIfRunning(identifiers) }
        var event = makeEvent(id: 505)
        event.title = String(repeating: "a", count: 300_000)

        let dispatched = dispatchHook(runner: runner, event: event, config: config, deadline: 5)
        identifiers = waitForProcessIdentifiers(in: identifierURL, count: 1, deadline: 2)

        let log = (try? String(contentsOf: runner.logURL, encoding: .utf8)) ?? ""
        #expect(dispatched)
        #expect(log.contains("exit=3"))
    }

    /// Runs the dispatch off the test thread so a hook that outlives its own
    /// timeout reports a failure instead of stalling the run.
    private func dispatchHook(
        runner: MeetingHookRunner,
        event: MeetingHookEvent,
        config: AppConfig,
        deadline: TimeInterval
    ) -> Bool {
        let finished = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            runner.executeIfConfigured(event: event, config: config)
            finished.signal()
        }
        if finished.wait(timeout: .now() + deadline) == .success {
            return true
        }
        Issue.record("hook dispatch did not finish within \(Int(deadline)) seconds")
        return false
    }

    private func processIdentifiers(in url: URL) -> [pid_t] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { pid_t($0) }
    }

    private func waitForProcessIdentifiers(in url: URL, count: Int, deadline: TimeInterval) -> [pid_t] {
        let limit = Date().addingTimeInterval(deadline)
        while Date() < limit {
            let identifiers = processIdentifiers(in: url)
            if identifiers.count >= count { return identifiers }
            usleep(10_000)
        }
        let identifiers = processIdentifiers(in: url)
        if identifiers.count < count {
            Issue.record("the hook recorded \(identifiers.count) of \(count) process identifiers")
        }
        return identifiers
    }

    private func isRunning(_ identifier: pid_t) -> Bool {
        guard identifier > 1 else { return false }
        return kill(identifier, 0) == 0 || errno == EPERM
    }

    private func killIfRunning(_ identifiers: [pid_t]) {
        for identifier in identifiers where isRunning(identifier) {
            kill(identifier, SIGKILL)
        }
    }

    private func waitForExit(of identifiers: [pid_t], deadline: TimeInterval) -> Bool {
        guard !identifiers.isEmpty else { return false }
        let limit = Date().addingTimeInterval(deadline)
        while Date() < limit {
            if identifiers.allSatisfy({ !isRunning($0) }) { return true }
            usleep(10_000)
        }
        return identifiers.allSatisfy { !isRunning($0) }
    }

    private func makeEvent(id: Int64) -> MeetingHookEvent {
        MeetingHookEvent(
            schemaVersion: 1,
            event: "meeting.completed",
            kind: "meeting",
            id: id,
            completedAt: "2026-04-24T12:34:56Z"
        )
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-hook-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeScript(directory: URL, name: String, body: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try Data(body.utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }
}
