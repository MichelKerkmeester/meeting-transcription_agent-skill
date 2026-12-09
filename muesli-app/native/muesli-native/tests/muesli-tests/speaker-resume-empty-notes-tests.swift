// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Resume Empty Notes Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// A resume that hears nothing new must leave the meeting's notes standing, and a capture
/// installed for a resume must hand its stop the hooks the join relies on.
@Suite("Speaker resume keeps notes", .serialized)
@MainActor
struct SpeakerResumeEmptyNotesTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let priorTranscript = "[00:00:01] Speaker 1: earlier synthetic words"
    private let storedNotes = "## Summary\nEarlier synthetic notes."

    private struct Environment {
        let store: DictationStore
        let controller: MuesliController
    }

    @Test("a resume with no new speech keeps the notes when the meeting read fails")
    func emptyResumeKeepsStoredNotes() async throws {
        try await withEnvironment { environment in
            let meetingID = try seedMeeting(in: environment.store)
            environment.controller.pendingResumePriorTranscript[meetingID] = priorTranscript
            let stopped = stoppedResult(transcript: "")
            #expect(!MeetingResumePolicy.hasNewTranscriptContent(prior: priorTranscript, new: stopped.rawTranscript))

            let merged = await environment.controller.mergedResumeResult(
                for: stopped,
                meetingID: meetingID,
                readMeeting: { _ in nil }
            )
            _ = try environment.controller.persistCompletedMeetingResult(
                merged,
                existingMeetingID: meetingID,
                preparedRecordingSave: PreparedMeetingRecordingSave(path: nil, error: nil)
            )

            let stored = try #require(try environment.store.meeting(id: meetingID))
            #expect(stored.formattedNotes == storedNotes)
            #expect(stored.rawTranscript.contains(priorTranscript))
        }
    }

    @Test("recording start gives the session its resume hooks")
    func installedCaptureCarriesResumeHooks() async throws {
        try await withEnvironment { environment in
            let meetingID = try seedMeeting(in: environment.store)
            environment.controller.installMeetingCapture(
                id: meetingID,
                title: "Synthetic meeting",
                calendarEventID: nil,
                backend: .parakeetEnglish,
                templateSnapshot: environment.controller.defaultMeetingTemplate()
            )
            environment.controller.pendingResumePriorTranscript[meetingID] = priorTranscript

            let capture = try #require(environment.controller.meetingCapture)
            #expect(capture.id == meetingID)
            #expect(capture.session.speakerNamingProvider != nil)
            let summaryLeftToCaller = await capture.session.summaryLeftToCaller?()
            #expect(summaryLeftToCaller == true)
        }
    }

    @Test("a resume hook answers for the meeting it was installed for")
    func resumeHookIgnoresAnotherMeetingsResume() async throws {
        try await withEnvironment { environment in
            let installedMeetingID = try seedMeeting(in: environment.store)
            let resumedMeetingID = try seedMeeting(in: environment.store)
            environment.controller.pendingResumePriorTranscript[resumedMeetingID] = priorTranscript
            environment.controller.installMeetingCapture(
                id: installedMeetingID,
                title: "Synthetic meeting",
                calendarEventID: nil,
                backend: .parakeetEnglish,
                templateSnapshot: environment.controller.defaultMeetingTemplate()
            )

            let capture = try #require(environment.controller.meetingCapture)
            #expect(capture.id == installedMeetingID)
            #expect(capture.session.speakerNamingProvider != nil)
            #expect(capture.session.summaryLeftToCaller != nil)
            let summaryLeftToCaller = await capture.session.summaryLeftToCaller?()
            #expect(summaryLeftToCaller == false)
            // Another meeting's outstanding resume must not reach this session's stop.
            #expect(environment.controller.pendingResumePriorTranscript[resumedMeetingID] == priorTranscript)
        }
    }

    /// Runs a test against a temporary support directory and removes it afterwards.
    private func withEnvironment(
        _ exercise: @MainActor (Environment) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-resume-empty-notes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = DictationStore(databaseURL: directory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: directory)
        )
        try await exercise(Environment(store: store, controller: controller))
    }

    /// A finished meeting with notes and a transcript, the shape a resume reopens.
    private func seedMeeting(in store: DictationStore) throws -> Int64 {
        try store.insertMeeting(
            title: "Synthetic meeting",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: priorTranscript,
            formattedNotes: storedNotes,
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    private func stoppedResult(transcript: String) -> MeetingSessionResult {
        MeetingSessionResult(
            title: "Synthetic meeting",
            originalTitle: "Synthetic meeting",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(120),
            endTime: meetingStart.addingTimeInterval(180),
            durationSeconds: 60,
            rawTranscript: transcript,
            formattedNotes: "",
            retainedRecordingURL: nil,
            retainedRecordingError: nil,
            systemRecordingURL: nil,
            templateSnapshot: MeetingTemplates.auto.snapshot
        )
    }
}
