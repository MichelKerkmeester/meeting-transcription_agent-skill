// ───────────────────────────────────────────────────────────────
// MODULE: Granola Guide Zoom Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

// The illustrated export guide is a bitmap with fixed proportions. It follows the zoom at full
// size and the sheet scrolls around it, because a guide held at a screen-capped width while the
// text around it zooms leaves the reader reading one picture at two sizes.

@MainActor
@Suite("Granola guide zoom")
struct GranolaGuideZoomTests {
    private let screen = CGSize(width: 3000, height: 2000)
    private let laptop = CGSize(width: 1470, height: 919)

    @Test("actual size lays the guide out at the design width and does not scroll")
    func actualSizeIsTheDesignWidth() {
        let layout = GranolaExportGuideView.guideLayout(factor: 1, visible: laptop)
        #expect(layout.fullWidth == 1048)
        #expect(layout.frameWidth == 1048)
        #expect(layout.scrolls == false)
    }

    @Test("a large screen takes the full zoomed guide without scrolling")
    func largeScreenTakesTheFullGuide() {
        let layout = GranolaExportGuideView.guideLayout(factor: 2, visible: screen)
        #expect(layout.fullWidth == 2096)
        #expect(layout.frameWidth == 2096)
        #expect(layout.scrolls == false)
    }

    @Test("a small screen caps the frame and scrolls the full guide")
    func smallScreenScrollsTheFullGuide() {
        let layout = GranolaExportGuideView.guideLayout(factor: 2, visible: laptop)
        #expect(layout.fullWidth == 2096)
        #expect(layout.frameWidth == 1323)
        #expect(layout.scrolls)
    }

    @Test("a step below actual size keeps the design width and does not scroll")
    func smallerStepsKeepTheDesignWidth() {
        let layout = GranolaExportGuideView.guideLayout(factor: 0.67, visible: laptop)
        #expect(layout.fullWidth == 1048)
        #expect(layout.frameWidth == 1048)
        #expect(layout.scrolls == false)
    }
}
