// ───────────────────────────────────────────────────────────────
// MODULE: Feedback Window Zoom Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

// The captures window is laid out at the zoom factor, so it has to open at the zoomed design size
// rather than at the design size and then be grown by the zoomed minimum, which is smaller.

@MainActor
@Suite("Feedback window zoom")
struct FeedbackWindowZoomTests {
    private let screen = CGSize(width: 3000, height: 2000)
    private let laptop = CGSize(width: 1470, height: 919)

    @Test("actual size is the design size on any screen and without one")
    func actualSizeIsTheDesignSize() {
        let design = CGSize(width: 760, height: 560)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 1, visible: screen) == design)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 1, visible: laptop) == design)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 1, visible: nil) == design)
    }

    @Test("a large screen takes the full zoomed design size")
    func largeScreenTakesTheZoomedSize() {
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 2, visible: screen)
            == CGSize(width: 1520, height: 1120))
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 2, visible: nil)
            == CGSize(width: 1520, height: 1120))
    }

    @Test("a small screen clamps the zoomed size to ninety percent of it")
    func smallScreenClampsToNinetyPercent() {
        let size = FeedbackCaptureWindowController.initialContentSize(factor: 2, visible: laptop)
        #expect(size.width == 1323)
        // The height is a fractional ninety percent, so it is compared with a tolerance.
        #expect(abs(size.height - 827.1) < 0.001, "\(size.height)")
    }

    @Test("the opening size never falls below the design size")
    func neverBelowTheDesignSize() {
        let design = CGSize(width: 760, height: 560)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 0.67, visible: screen) == design)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 0.67, visible: nil) == design)
        #expect(FeedbackCaptureWindowController.initialContentSize(factor: 2, visible: CGSize(width: 300, height: 200))
            == design)
    }
}
