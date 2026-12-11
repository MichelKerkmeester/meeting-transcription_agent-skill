// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Playback Model Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Meeting playback")
@MainActor
struct MeetingPlaybackModelTests {
    @Test("skip clamps to the recording bounds")
    func skipClampsToRecordingBounds() {
        #expect(MeetingPlaybackModel.skipTarget(current: 10, delta: -15, duration: 100) == 0)
        #expect(MeetingPlaybackModel.skipTarget(current: 50, delta: 15, duration: 100) == 65)
        #expect(MeetingPlaybackModel.skipTarget(current: 95, delta: 15, duration: 100) == 100)
        // A recording that has not reported its length yet cannot move anywhere.
        #expect(MeetingPlaybackModel.skipTarget(current: 50, delta: 15, duration: 0) == 0)
    }

    @Test("rates stay in the offered order and label without trailing zeros")
    func ratesAndLabels() {
        #expect(MeetingPlaybackModel.rates == [1, 1.25, 1.5, 2])
        #expect(MeetingPlaybackModel.rateLabel(1) == "1x")
        #expect(MeetingPlaybackModel.rateLabel(1.25) == "1.25x")
        #expect(MeetingPlaybackModel.rateLabel(1.5) == "1.5x")
        #expect(MeetingPlaybackModel.rateLabel(2) == "2x")
    }

    @Test("space belongs to text views and toggles playback everywhere else")
    func spaceOwnershipFollowsFirstResponder() {
        // A text view is what AppKit puts behind the caret, including the field editor of
        // every text field, so space there must type rather than toggle.
        #expect(MeetingPlaybackModel.spaceTogglesPlayback(firstResponder: NSTextView()) == false)
        #expect(MeetingPlaybackModel.spaceTogglesPlayback(firstResponder: nil))
        #expect(MeetingPlaybackModel.spaceTogglesPlayback(firstResponder: NSView()))
    }

    @Test("an unloaded model ignores transport calls")
    func unloadedModelIgnoresTransportCalls() {
        let model = MeetingPlaybackModel()
        #expect(model.rate == 1)
        #expect(model.isLoaded == false)

        model.toggle()
        model.skip(by: 15)
        model.setRate(1.5)
        model.tick()
        model.seek(toFraction: 0.5)
        model.seek(toTime: 10)

        #expect(model.isPlaying == false)
        #expect(model.currentTime == 0)
        #expect(model.duration == 0)
        #expect(model.isLoaded == false)
    }
}
