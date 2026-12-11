// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Mark Moment Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Mark this moment")
struct MeetingMarkMomentTests {

    /// A fixed wall clock reading in the given zone, so the test never reads the current time.
    private func fixedDate(hour: Int, minute: Int, second: Int, timeZone: TimeZone) -> Date {
        var components = DateComponents()
        components.year = 2025
        components.month = 3
        components.day = 14
        components.hour = hour
        components.minute = minute
        components.second = second
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let date = calendar.date(from: components) else {
            Issue.record("Could not build the fixed date")
            return Date(timeIntervalSince1970: 0)
        }
        return date
    }

    @Test("the prefix uses the transcript clock format")
    func prefixUsesClockFormat() {
        let utc = TimeZone(secondsFromGMT: 0) ?? .current
        let date = fixedDate(hour: 14, minute: 3, second: 20, timeZone: utc)

        #expect(MeetingMark.prefix(for: date, timeZone: utc) == "[14:03:20] ")
    }

    @Test("leading zeros are kept")
    func prefixKeepsLeadingZeros() {
        let utc = TimeZone(secondsFromGMT: 0) ?? .current
        let date = fixedDate(hour: 9, minute: 5, second: 7, timeZone: utc)

        #expect(MeetingMark.prefix(for: date, timeZone: utc) == "[09:05:07] ")
    }

    @Test("the prefix is read in the given time zone")
    func prefixHonoursTimeZone() {
        let utc = TimeZone(secondsFromGMT: 0) ?? .current
        let ahead = TimeZone(secondsFromGMT: 2 * 60 * 60) ?? utc
        let date = fixedDate(hour: 14, minute: 3, second: 20, timeZone: utc)

        #expect(MeetingMark.prefix(for: date, timeZone: ahead) == "[16:03:20] ")
    }

    @Test("an empty document takes the prefix alone")
    func insertionAtEmptyText() {
        #expect(MeetingMark.insertion(prefix: "[14:03:20] ", textBeforeCursor: "") == "[14:03:20] ")
    }

    @Test("a line that already ended takes the prefix alone")
    func insertionAfterNewline() {
        #expect(MeetingMark.insertion(prefix: "[14:03:20] ", textBeforeCursor: "Agenda\n") == "[14:03:20] ")
    }

    @Test("mid line the mark starts a new line")
    func insertionMidLine() {
        #expect(MeetingMark.insertion(prefix: "[14:03:20] ", textBeforeCursor: "Agenda") == "\n[14:03:20] ")
    }
}
