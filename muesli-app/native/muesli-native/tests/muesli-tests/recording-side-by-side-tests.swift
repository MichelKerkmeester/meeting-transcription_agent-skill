// ───────────────────────────────────────────────────────────────
// MODULE: Recording Side By Side Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Recording side by side")
struct RecordingSideBySideTests {
    @Test("a wide content area shows notes and the live transcript side by side")
    func wideContentUsesSideBySide() {
        #expect(MeetingDetailView.usesRecordingSideBySide(contentWidth: 880, zoomFactor: 1))
    }

    @Test("a content area just below the threshold keeps the single pane swap")
    func narrowContentKeepsTheSwap() {
        #expect(!MeetingDetailView.usesRecordingSideBySide(contentWidth: 879, zoomFactor: 1))
    }

    @Test("the threshold follows the zoom factor so the same layout point switches")
    func thresholdScalesWithZoom() {
        #expect(MeetingDetailView.usesRecordingSideBySide(contentWidth: 1320, zoomFactor: 1.5))
        #expect(!MeetingDetailView.usesRecordingSideBySide(contentWidth: 1319, zoomFactor: 1.5))
    }

    @Test("an unmeasured or empty width never splits the recording pane")
    func unmeasuredWidthDoesNotSplit() {
        #expect(!MeetingDetailView.usesRecordingSideBySide(contentWidth: 0, zoomFactor: 1))
        #expect(!MeetingDetailView.usesRecordingSideBySide(contentWidth: -1, zoomFactor: 1))
    }
}
