// ───────────────────────────────────────────────────────────────
// MODULE: Time Turner Focus Zoom Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import CoreGraphics
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

// The focus viewer builds its root view once, so a zoom step cannot arrive through the initial
// value it was given. These cases hold the viewer size to the numbers it opened with, and prove
// that a zoom change reaches an open viewer as a new size and a new frame while the reader keeps
// the moment they are on.

@MainActor
@Suite("Time Turner focus zoom", .serialized)
struct TimeTurnerFocusZoomTests {
    /// An invented display. The visible area is the size the dashboard sizing cases use, so the
    /// numbers stay comparable with the rest of the zoom work.
    private static let display = CGRect(x: 0, y: 0, width: 1470, height: 959)
    private static let visible = CGRect(x: 0, y: 25, width: 1470, height: 919)

    /// Fires once when the size the explorer reads is written again.
    private final class SizeWriteProbe: @unchecked Sendable {
        private(set) var wrote = false
        private(set) var value: CGSize?

        init(_ box: TimeTurnerFocusSize) {
            withObservationTracking {
                value = box.value
            } onChange: { [self] in
                wrote = true
            }
        }
    }

    @Test("the viewer keeps the size and place it opened with at actual size")
    func keepsItsNumbersAtActualSize() {
        let size = TimeTurnerFocusPresenter.viewerSize(available: Self.visible.size, factor: 1)
        #expect(size == CGSize(width: 1280, height: 871),
                "the viewer is \(size) at actual size")
        let frame = TimeTurnerFocusPresenter.viewerFrame(size: size, screenFrame: Self.display,
                                                         visibleFrame: Self.visible)
        #expect(frame == CGRect(x: 95, y: 49, width: 1280, height: 871),
                "the viewer sits at \(frame) at actual size")
    }

    @Test("the viewer grows with the zoom and stops at the visible area")
    func growsWithTheZoom() {
        let size = TimeTurnerFocusPresenter.viewerSize(available: Self.visible.size, factor: 2)
        #expect(size == CGSize(width: 1342, height: 823),
                "the viewer is \(size) at twice the zoom")
    }

    @Test("the 320 point floor holds on a screen smaller than the floor")
    func keepsTheFloorOnASmallScreen() {
        for factor in [CGFloat(1), 2] {
            let size = TimeTurnerFocusPresenter.viewerSize(available: CGSize(width: 300, height: 300),
                                                           factor: factor)
            #expect(size == CGSize(width: 320, height: 320),
                    "a 300 by 300 screen gives \(size) at \(factor)")
        }
    }

    @Test("a zoom change moves an open viewer and keeps it centred")
    func zoomChangeMovesAnOpenViewer() {
        let box = TimeTurnerFocusSize(
            TimeTurnerFocusPresenter.viewerSize(available: Self.visible.size, factor: 1))
        let host = NSView(frame: TimeTurnerFocusPresenter.viewerFrame(size: box.value,
                                                                     screenFrame: Self.display,
                                                                     visibleFrame: Self.visible))
        let before = host.frame

        TimeTurnerFocusPresenter.reflow(viewer: host, size: box, screenFrame: Self.display,
                                        visibleFrame: Self.visible, factor: 2)

        #expect(box.value == CGSize(width: 1342, height: 823),
                "the explorer still reads \(box.value) after the zoom change")
        #expect(host.frame == CGRect(x: 64, y: 73, width: 1342, height: 823),
                "the hosting view sits at \(host.frame) after the zoom change")
        #expect(host.frame.midX == before.midX && host.frame.midY == before.midY,
                "the viewer moved off the middle of the visible area")
    }

    @Test("a zoom change reaches the explorer through the size it reads")
    func zoomChangeReachesTheExplorer() {
        let box = TimeTurnerFocusSize(
            TimeTurnerFocusPresenter.viewerSize(available: Self.visible.size, factor: 1))
        let host = NSView(frame: .zero)
        let probe = SizeWriteProbe(box)
        #expect(!probe.wrote, "something wrote the size before the zoom changed")

        TimeTurnerFocusPresenter.reflow(viewer: host, size: box, screenFrame: Self.display,
                                        visibleFrame: Self.visible, factor: 2)

        #expect(probe.wrote, "the explorer was never told the new size, so it kept the old one")
        #expect(probe.value == CGSize(width: 1280, height: 871),
                "the explorer read \(probe.value) before the zoom change")
    }
}
