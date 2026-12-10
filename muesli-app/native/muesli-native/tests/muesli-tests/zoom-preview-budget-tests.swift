// ───────────────────────────────────────────────────────────────
// MODULE: Zoom Preview Budget Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import Testing
@testable import MuesliNativeApp

// Every case passes its own factor, so the process-wide zoom is only ever a value here.

@Suite("Zoom preview decode budget")
struct ZoomPreviewBudgetTests {
    /// The pixel budgets the preview call sites ask for at actual size.
    private static let bases: [CGFloat] = [200, 320, 400, 480, 1800, 3000]

    @Test("actual size keeps every base budget bit for bit")
    func actualSizeIsTheBase() {
        for base in Self.bases {
            let budget = MuesliZoomWindowSizing.zoomedPixelBudget(base, factor: MuesliZoomStep.actualSize.factor)
            #expect(budget.bitPattern == base.bitPattern)
        }
        #expect(MuesliZoomWindowSizing.zoomedPixelBudget(400, factor: 1) == 400)
    }

    @Test("a larger window buys more pixels for the preview it draws")
    func zoomGrowsTheBudget() {
        for base in Self.bases {
            #expect(MuesliZoomWindowSizing.zoomedPixelBudget(base, factor: MuesliZoomStep.percent200.factor) == base * 2)
            #expect(MuesliZoomWindowSizing.zoomedPixelBudget(base, factor: MuesliZoomStep.percent150.factor) == base * 1.5)
        }
        #expect(MuesliZoomWindowSizing.zoomedPixelBudget(400, factor: 1.25) == 500)
        #expect(MuesliZoomWindowSizing.zoomedPixelBudget(480, factor: 1.75) == 840)
    }

    @Test("a smaller window never decodes fewer pixels than the base")
    func smallerStepsKeepTheBase() {
        let smaller: [MuesliZoomStep] = [.percent67, .percent75, .percent80, .percent90]
        for step in smaller {
            for base in Self.bases {
                #expect(MuesliZoomWindowSizing.zoomedPixelBudget(base, factor: step.factor) == base)
            }
        }
        #expect(MuesliZoomWindowSizing.zoomedPixelBudget(400, factor: 0) == 400)
        #expect(MuesliZoomWindowSizing.zoomedPixelBudget(400, factor: -2) == 400)
    }

    @Test("the preview cache key carries the budget")
    func cacheKeyCarriesTheBudget() {
        let actual = MemoryPreviewCache.key(path: "/captures/a.png", frameIndex: 3, budget: 400)
        let zoomed = MemoryPreviewCache.key(path: "/captures/a.png", frameIndex: 3, budget: 800)
        #expect(actual != zoomed)
        #expect(MemoryPreviewCache.key(path: "/captures/a.png", frameIndex: 3, budget: 400) == actual)
        #expect(MemoryPreviewCache.key(path: "/captures/a.png", frameIndex: nil, budget: 400)
            != MemoryPreviewCache.key(path: "/captures/a.png", frameIndex: 0, budget: 400))
        #expect(MemoryPreviewCache.key(path: "/captures/b.png", frameIndex: 3, budget: 400) != actual)
    }
}
