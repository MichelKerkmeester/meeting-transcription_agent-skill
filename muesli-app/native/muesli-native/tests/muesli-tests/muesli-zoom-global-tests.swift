// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Zoom Global Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

/// Changes the process-wide `MuesliTheme.zoom`, so it runs only in its own process
/// (`MUESLI_ZOOM_GLOBAL_TESTS=1`). In the parallel core run it would race every pixel and size
/// assertion that expects actual size.
@MainActor
@Suite(
    "Process-wide zoom",
    .serialized,
    .enabled(if: ProcessInfo.processInfo.environment["MUESLI_ZOOM_GLOBAL_TESTS"] == "1")
)
struct MuesliZoomGlobalTests {
    /// Reads sizes the way pages do: a type token, a spacing token, a corner token, `rem` and a
    /// system text style.
    private struct TokenProbe: View {
        var body: some View {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                PageTitle("Zoom probe")
                Text("Body text").font(MuesliTheme.body())
                Text("Caption text").font(MuesliTheme.textStyle(.caption))
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .fill(Color.blue)
                    .frame(width: rem(120), height: rem(24))
            }
            .padding(MuesliTheme.spacing16)
            .fixedSize()
            .font(MuesliTheme.body())
        }
    }

    /// Sets the live zoom without leaving it in the test runner's defaults, so a crash here never
    /// starts a later run at another zoom.
    func setGlobalZoom(_ step: MuesliZoomStep) {
        MuesliTheme.zoom.set(step)
        UserDefaults.standard.removeObject(forKey: MuesliZoom.preferenceKey)
    }

    func host<Content: View>(_ content: Content) -> (NSWindow, NSHostingView<Content>) {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        return (window, host)
    }

    func settle(_ view: NSView) async {
        for _ in 0..<10 {
            view.layoutSubtreeIfNeeded()
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    @Test("a live zoom resizes the same hosted view to what a fresh view at that zoom measures")
    func liveZoomEqualsFreshBuild() async {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }

        let (liveWindow, live) = host(TokenProbe())
        defer { liveWindow.contentView = nil }
        await settle(live)
        let actualSize = live.fittingSize

        setGlobalZoom(.percent150)
        await settle(live)
        let zoomedLive = live.fittingSize

        let (freshWindow, fresh) = host(TokenProbe())
        defer { freshWindow.contentView = nil }
        await settle(fresh)
        let zoomedFresh = fresh.fittingSize

        #expect(zoomedLive == zoomedFresh)
        #expect(zoomedLive.width > actualSize.width * 1.3)
        #expect(zoomedLive.height > actualSize.height * 1.3)

        setGlobalZoom(.actualSize)
        await settle(live)
        #expect(live.fittingSize == actualSize)
    }

    @Test("a fixed-scale view keeps its size at every zoom")
    func fixedMetricsIgnoreZoom() async {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let probe = Text("Notch label")
            .font(MuesliTheme.fixed.body())
            .padding(MuesliTheme.fixed.spacing8)
            .fixedSize()
        let (window, view) = host(probe)
        defer { window.contentView = nil }
        await settle(view)
        let actualSize = view.fittingSize
        setGlobalZoom(.percent200)
        await settle(view)
        #expect(view.fittingSize == actualSize)
    }

    @Test("the theme tokens, rem and the live metrics all follow the process-wide zoom")
    func themeTokensFollowTheLiveZoom() {
        defer { setGlobalZoom(.actualSize) }
        let tokens: [(String, () -> CGFloat, CGFloat)] = [
            ("pageTop", { MuesliTheme.pageTop }, 8), ("pageInset", { MuesliTheme.pageInset }, 32),
            ("readingWidth", { MuesliTheme.readingWidth }, 720),
            ("spacing4", { MuesliTheme.spacing4 }, 4), ("spacing8", { MuesliTheme.spacing8 }, 8),
            ("spacing12", { MuesliTheme.spacing12 }, 12), ("spacing16", { MuesliTheme.spacing16 }, 16),
            ("spacing20", { MuesliTheme.spacing20 }, 20), ("spacing24", { MuesliTheme.spacing24 }, 24),
            ("spacing32", { MuesliTheme.spacing32 }, 32),
            ("cornerSmall", { MuesliTheme.cornerSmall }, 6), ("cornerMedium", { MuesliTheme.cornerMedium }, 10),
            ("cornerLarge", { MuesliTheme.cornerLarge }, 14), ("cornerXL", { MuesliTheme.cornerXL }, 20),
            ("rem", { rem(14) }, 14),
            ("live metrics", { MuesliTheme.metrics.rem(14) }, 14),
        ]
        for step in [MuesliZoomStep.actualSize, .percent200, .percent67] {
            setGlobalZoom(step)
            for (name, read, base) in tokens {
                #expect(read() == base * step.factor, "\(name) at \(step.rawValue)%")
            }
            #expect(MuesliTheme.fixed.spacing8 == 8, "the fixed scale moved at \(step.rawValue)%")
        }
    }
}
