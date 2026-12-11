// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Metrics Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

// Every case builds its own `MuesliMetrics` value, so the process-wide zoom is only read, never set.

@Suite("Zoom metrics")
struct MuesliMetricsTests {
    private static let sweep: [CGFloat] = [0, -0.0, -4, 0.5, 1, 1.25, 13, 26, 720, 1_000, .leastNonzeroMagnitude]

    @Test("rem at actual size returns every value bit for bit")
    func remAtActualSizeIsIdentity() {
        let metrics = MuesliMetrics(factor: MuesliZoomStep.actualSize.factor)
        for value in Self.sweep {
            #expect(metrics.rem(value).bitPattern == value.bitPattern)
        }
        let size = CGSize(width: 13, height: 0.5)
        #expect(metrics.rem(size) == size)
        #expect(MuesliMetrics.fixed == metrics)
    }

    @Test("rem scales lengths by the factor")
    func remScales() {
        let double = MuesliMetrics(factor: 2)
        for value in Self.sweep {
            #expect(double.rem(value) == value * 2)
        }
        #expect(double.rem(CGSize(width: 260, height: 300)) == CGSize(width: 520, height: 600))
        #expect(MuesliMetrics(factor: 1.25).spacing8 == 10)
        #expect(MuesliMetrics(factor: 0.5).cornerMedium == 4)
    }

    @Test("layout tokens keep their values at actual size and scale with the factor")
    func layoutTokens() {
        let actual = MuesliMetrics.fixed
        let expected: [(KeyPath<MuesliMetrics, CGFloat>, CGFloat)] = [
            (\.pageTop, 8), (\.pageInset, 32), (\.readingWidth, 720),
            (\.spacing4, 4), (\.spacing8, 8), (\.spacing12, 12), (\.spacing16, 16),
            (\.spacing20, 20), (\.spacing24, 24), (\.spacing32, 32),
            (\.cornerSmall, 6), (\.cornerMedium, 8), (\.cornerLarge, 16), (\.cornerXL, 20),
        ]
        let double = MuesliMetrics(factor: 2)
        for (path, value) in expected {
            #expect(actual[keyPath: path].bitPattern == value.bitPattern)
            #expect(double[keyPath: path] == value * 2)
        }
    }

    @Test("page width tokens are 960 and 1240 at actual size and scale with the factor")
    func pageWidthTokens() {
        let actual = MuesliMetrics.fixed
        let expected: [(KeyPath<MuesliMetrics, CGFloat>, CGFloat)] = [
            (\.pageMaxWidth, 960), (\.pageWideMaxWidth, 1240),
        ]
        let double = MuesliMetrics(factor: 2)
        for (path, value) in expected {
            #expect(actual[keyPath: path].bitPattern == value.bitPattern)
            #expect(double[keyPath: path] == value * 2)
        }
    }

    @Test("the 6 pt spacing step is 6 at actual size and scales with the factor")
    func spacingSixToken() {
        #expect(MuesliMetrics.fixed.spacing6.bitPattern == CGFloat(6).bitPattern)
        #expect(MuesliMetrics(factor: 2).spacing6 == 12)
        #expect(MuesliTheme.spacing6 == MuesliMetrics.fixed.spacing6)
    }

    @Test("the opacity set rises in fixed steps from faint to heavy")
    func opacitySet() {
        let values = [
            MuesliTheme.opacityFaint, MuesliTheme.opacitySubtle, MuesliTheme.opacityLight,
            MuesliTheme.opacityMedium, MuesliTheme.opacityStrong, MuesliTheme.opacityHeavy,
        ]
        #expect(values == [0.05, 0.10, 0.20, 0.40, 0.60, 0.80])
    }

    @Test("the theme's static tokens read the live zoom, which tests leave at actual size")
    func themeTokensMatchLiveMetrics() {
        let live = MuesliMetrics.live
        #expect(live.factor == MuesliTheme.zoom.factor)
        #expect(MuesliTheme.spacing8 == live.spacing8)
        #expect(MuesliTheme.pageInset == live.pageInset)
        #expect(MuesliTheme.readingWidth == live.readingWidth)
        #expect(MuesliTheme.cornerXL == live.cornerXL)
        #expect(rem(14) == live.rem(14))
        #expect(MuesliTheme.fixed == .fixed)
    }

    @Test("fonts at actual size are the same values the theme built before zoom existed")
    func fontsAtActualSize() {
        let metrics = MuesliMetrics.fixed
        #expect(metrics.font(size: 14) == MuesliTheme.unscaledFont(size: 14, weight: .regular, design: .default))
        #expect(metrics.title1() == MuesliTheme.unscaledFont(size: 26, weight: .semibold, design: .default))
        #expect(metrics.metadata() == MuesliTheme.unscaledFont(size: 11, weight: .medium, design: .default))
        #expect(metrics.font(size: 12, design: .monospaced) == Font.system(size: 12, weight: .regular, design: .monospaced))
        #expect(MuesliMetrics(factor: 2).body() == MuesliTheme.unscaledFont(size: 28, weight: .regular, design: .default))
        #expect(MuesliMetrics(factor: 2).body() != metrics.body())
    }

    @Test("system text styles stay the call site's own style at actual size")
    func textStylesAtActualSize() {
        let metrics = MuesliMetrics.fixed
        let styles: [(Font.TextStyle, Font)] = [
            (.largeTitle, .largeTitle), (.title, .title), (.title2, .title2), (.title3, .title3),
            (.headline, .headline), (.subheadline, .subheadline), (.body, .body), (.callout, .callout),
            (.footnote, .footnote), (.caption, .caption), (.caption2, .caption2),
        ]
        for (style, font) in styles {
            #expect(metrics.textStyle(style) == font)
        }
        #expect(MuesliMetrics(factor: 2).textStyle(.caption) != Font.caption)
    }

    @Test("a menu label symbol is the plain symbol at actual size and grows with the factor above it")
    @MainActor
    func menuLabelSymbolFollowsFactor() {
        func width(_ image: Image) -> CGFloat {
            let host = NSHostingView(rootView: image)
            host.layoutSubtreeIfNeeded()
            return host.fittingSize.width
        }
        let plain = width(Image(systemName: "ellipsis"))
        #expect(plain > 0)
        #expect(width(MuesliMetrics.fixed.menuLabelSymbol("ellipsis")) == plain)
        let doubled = width(MuesliMetrics(factor: 2).menuLabelSymbol("ellipsis"))
        #expect(doubled > plain * 1.6, "a zoomed menu symbol stayed at \(doubled) against \(plain)")
        #expect(width(MuesliMetrics(factor: 0.67).menuLabelSymbol("ellipsis")) < plain)
    }

    @Test("native controls step through the control sizes instead of scaling")
    func controlSizes() {
        #expect(MuesliMetrics.fixed.controlSize(.small) == .small)
        #expect(MuesliMetrics.fixed.controlSize(.regular) == .regular)
        #expect(MuesliMetrics(factor: 1.1).controlSize(.small) == .small)
        #expect(MuesliMetrics(factor: 0.9).controlSize(.small) == .small)
        #expect(MuesliMetrics(factor: 1.25).controlSize(.small) == .regular)
        #expect(MuesliMetrics(factor: 1.5).controlSize(.small) == .regular)
        #expect(MuesliMetrics(factor: 1.75).controlSize(.small) == .large)
        #expect(MuesliMetrics(factor: 2).controlSize(.regular) == .extraLarge)
        #expect(MuesliMetrics(factor: 2).controlSize(.large) == .extraLarge)
        #expect(MuesliMetrics(factor: 0.75).controlSize(.regular) == .small)
        #expect(MuesliMetrics(factor: 0.67).controlSize(.small) == .mini)
        #expect(MuesliMetrics(factor: 0.67).controlSize(.mini) == .mini)
    }

    @Test("the dashboard minimum is the base at actual size on every screen")
    func dashboardMinimumAtActualSize() {
        let screens: [CGSize?] = [nil, CGSize(width: 400, height: 300), CGSize(width: 1440, height: 875),
                                  CGSize(width: 6016, height: 3384)]
        for visible in screens {
            let minimum = DashboardWindowLayout.minimumContentSize(factor: MuesliZoomStep.actualSize.factor, visible: visible)
            #expect(minimum == CGSize(width: 520, height: 600))
        }
        for step in MuesliZoomStep.allCases where step <= .actualSize {
            #expect(DashboardWindowLayout.minimumContentSize(factor: step.factor, visible: nil) == CGSize(width: 520, height: 600))
        }
    }

    @Test("the zoomed dashboard minimum grows with the zoom and stops at 90% of the screen")
    func dashboardMinimumZoomed() {
        let laptop = CGSize(width: 1440, height: 900)
        #expect(DashboardWindowLayout.minimumContentSize(factor: 2, visible: laptop) == CGSize(width: 1040, height: 810))
        #expect(DashboardWindowLayout.minimumContentSize(factor: 1.5, visible: laptop) == CGSize(width: 780, height: 810))
        #expect(DashboardWindowLayout.minimumContentSize(factor: 2, visible: nil) == CGSize(width: 1040, height: 1200))
        #expect(DashboardWindowLayout.minimumContentSize(factor: 2, visible: CGSize(width: 6016, height: 3384))
            == CGSize(width: 1040, height: 1200))
    }

    @Test("secondary windows share the same clamp")
    func secondaryWindowMinimum() {
        let base = CGSize(width: 540, height: 400)
        let laptop = CGSize(width: 1440, height: 900)
        #expect(MuesliZoomWindowSizing.contentSize(base: base, factor: 1, visible: laptop) == base)
        #expect(MuesliZoomWindowSizing.contentSize(base: base, factor: 2, visible: laptop) == CGSize(width: 1080, height: 800))
        #expect(MuesliZoomWindowSizing.contentSize(base: base, factor: 0.67, visible: laptop) == base)
        // A screen smaller than the base never pushes the minimum below the designed base.
        #expect(MuesliZoomWindowSizing.contentSize(base: base, factor: 2, visible: CGSize(width: 300, height: 200)) == base)
    }

    @Test("the share sheet preview is bounded above actual size so the sheet fits the screen")
    func sharePreviewBoundFitsScreen() {
        let laptop = CGSize(width: 1440, height: 875)
        // At actual size and below there is no bound, whatever the screen.
        for step in MuesliZoomStep.allCases where step <= .actualSize {
            #expect(InsightsShareSheet.previewMaxWidth(factor: step.factor, visible: laptop) == nil)
        }
        #expect(InsightsShareSheet.previewMaxWidth(factor: 2, visible: nil) == nil)
        // Zoomed, the bound is what is left of 90 percent of the screen height after the chrome
        // (about 160 points at actual size, scaled), at the card's 1200 by 630 ratio.
        let expected: [(MuesliZoomStep, CGFloat)] = [
            (.percent110, 1164.8), (.percent125, 1119.0), (.percent150, 1042.9),
            (.percent175, 966.7), (.percent200, 890.5),
        ]
        for (step, width) in expected {
            let bound = try? #require(InsightsShareSheet.previewMaxWidth(factor: step.factor, visible: laptop))
            #expect(abs((bound ?? 0) - width) < 0.5, "\(step.rawValue)%: \(String(describing: bound))")
        }
        // A screen too short for the bound still gets the preview an unzoomed sheet has.
        #expect(InsightsShareSheet.previewMaxWidth(factor: 2, visible: CGSize(width: 1440, height: 300)) == 832)
    }

    @Test("a window at actual size keeps its frame and the base minimum")
    @MainActor
    func windowMinimumAtActualSize() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 180, y: 140, width: 1120, height: 790),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let frame = window.frame
        window.applyZoomedContentMinimum(base: DashboardWindowLayout.baseContentSize, factor: MuesliZoomStep.actualSize.factor)
        #expect(window.contentMinSize == NSSize(width: 520, height: 600))
        #expect(window.frame == frame)
    }

    @Test("a zoomed window raises its minimum and grows to it, keeping its top edge")
    @MainActor
    func windowGrowsToZoomedMinimum() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 540, height: 610),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        // Start just under the top of the screen, so growing downward never needs the bottom clamp.
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            window.setFrameTopLeftPoint(NSPoint(x: visible.minX + 40, y: visible.maxY - 20))
        }
        let top = window.frame.maxY
        window.applyZoomedContentMinimum(base: DashboardWindowLayout.baseContentSize, factor: 1.5)
        let minimum = window.contentMinSize
        #expect(minimum.width > 520)
        #expect(minimum.height >= 600)
        let content = window.contentRect(forFrameRect: window.frame)
        #expect(content.width >= minimum.width)
        #expect(content.height >= minimum.height)
        #expect(window.frame.maxY == top)
    }

    @Test("the compact quick notes breakpoint compares in unzoomed points")
    func compactBreakpointAtActualSize() {
        #expect(DashboardWindowLayout.usesCompactQuickNotes(width: 599, hasOpenMeeting: true))
        #expect(!DashboardWindowLayout.usesCompactQuickNotes(width: 600, hasOpenMeeting: true))
        #expect(!DashboardWindowLayout.usesCompactQuickNotes(width: 1199, hasOpenMeeting: false))
    }

    @Test("surfaces are zoomable unless an exempt host says otherwise")
    func exemptionKeyDefaultsToZoomable() {
        var environment = EnvironmentValues()
        #expect(!environment.muesliZoomExempt)
        environment.muesliZoomExempt = true
        #expect(environment.muesliZoomExempt)
    }
}
