// ───────────────────────────────────────────────────────────────
// MODULE: Transcript Play From Line Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Transcript play from line")
struct TranscriptPlayFromLineTests {
    /// A fixed zone keeps a clock time in a test meaning one instant, which the
    /// arithmetic between two clock times depends on.
    private static let zone = TimeZone(secondsFromGMT: 0) ?? .current

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }()

    /// A start time on one fixed day, so the arithmetic is about the clock only.
    private static func startDate(_ clock: String) -> Date {
        let parts = clockParts(clock)
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 4
        components.hour = parts.hour
        components.minute = parts.minute
        components.second = parts.second
        return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }

    private static func clockParts(_ clock: String) -> (hour: Int, minute: Int, second: Int) {
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 3 else { return (0, 0, 0) }
        return (parts[0], parts[1], parts[2])
    }

    private static func offset(_ lineTime: String, start startTime: String, duration: TimeInterval) -> TimeInterval? {
        TranscriptPlayback.offset(
            lineTime: lineTime,
            meetingStart: startDate(startTime),
            recordingDuration: duration,
            calendar: calendar
        )
    }

    @Test("a line inside the recording maps to its offset")
    func offsetInsideRecording() {
        #expect(Self.offset("14:03:20", start: "14:00:00", duration: 3600) == 200)
        #expect(Self.offset("14:00:00", start: "14:00:00", duration: 3600) == 0)
    }

    @Test("a line at the end of the recording is still placeable")
    func offsetAtRecordingEnd() {
        #expect(Self.offset("15:00:00", start: "14:00:00", duration: 3600) == 3600)
    }

    @Test("a line before the meeting start cannot be placed")
    func offsetBeforeStart() {
        // Reading a clock that runs backwards as the same day would put this line
        // almost a day into a one hour recording, so it has no place at all.
        #expect(Self.offset("13:59:00", start: "14:00:00", duration: 3600) == nil)
    }

    @Test("a meeting that crosses midnight keeps its early lines placeable")
    func offsetAcrossMidnight() {
        #expect(Self.offset("00:01:00", start: "23:59:00", duration: 600) == 120)
        #expect(Self.offset("00:12:00", start: "23:59:00", duration: 600) == nil)
    }

    @Test("a line past the end of the recording has no offset")
    func offsetPastRecordingEnd() {
        #expect(Self.offset("15:30:00", start: "14:00:00", duration: 3600) == nil)
    }

    @Test("a time that is not a clock time has no offset")
    func offsetRejectsOtherTimes() {
        #expect(Self.offset("14:03", start: "14:00:00", duration: 3600) == nil)
        #expect(Self.offset("", start: "14:00:00", duration: 3600) == nil)
        #expect(Self.offset("14:03:61", start: "14:00:00", duration: 3600) == nil)
        #expect(Self.offset("2:03:20 pm", start: "14:00:00", duration: 3600) == nil)
    }

    @Test("the line being spoken is the last one that has started")
    func activeLineFollowsTheClock() {
        let lines: [(id: Int, offset: TimeInterval)] = [(0, 0), (1, 10), (2, 30)]
        #expect(TranscriptPlayback.activeLineID(at: 15, lines: lines) == 1)
        #expect(TranscriptPlayback.activeLineID(at: 0, lines: lines) == 0)
        #expect(TranscriptPlayback.activeLineID(at: 30, lines: lines) == 2)
        #expect(TranscriptPlayback.activeLineID(at: 45, lines: lines) == 2)
    }

    @Test("no line is being spoken before the first one starts")
    func activeLineBeforeFirst() {
        let lines: [(id: Int, offset: TimeInterval)] = [(0, 12), (1, 40)]
        #expect(TranscriptPlayback.activeLineID(at: 5, lines: lines) == nil)
    }

    @Test("a transcript without lines has no active line")
    func activeLineWithoutLines() {
        #expect(TranscriptPlayback.activeLineID(at: 5, lines: []) == nil)
    }
}
