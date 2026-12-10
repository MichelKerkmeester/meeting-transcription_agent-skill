// ───────────────────────────────────────────────────────────────
// MODULE: Zoom Sheet Fit Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import CoreGraphics
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

// A sheet grows with the zoom, so its ceiling has to be the window that presents it and not the
// display. The two only agree when the window fills the display, and the dashboard opens smaller
// than that. These cases hold the sheet sizes to both ceilings and prove a sheet can read the
// window size the dashboard publishes.

@MainActor
@Suite("Zoom sheet fit", .serialized)
struct ZoomSheetFitTests {
    /// The visible frame of the fixture display.
    private static let visibleFrame = CGSize(width: 1470, height: 919)

    /// The content size the dashboard opens with. A zoom step raises the window minimum and grows
    /// the window to it, but never grows the window towards the display, so this stays the real
    /// parent for the sheets a user meets.
    private static let openingWindowContent = CGSize(width: 1120, height: 790)

    private static let zoomedFactors: [CGFloat] = [1.75, 2]

    /// Every sheet that sizes itself from the zoom, with the size its base resolves to at actual
    /// size. Where the zoomed frame offers a range, the widest value it allows is the one tested,
    /// because that is the overhang the user can reach.
    private struct Sheet: Sendable {
        let name: String
        let base: CGSize
    }

    private static let sheets: [Sheet] = [
        Sheet(name: "diagnostic incident report", base: CGSize(width: 720, height: 460)),
        Sheet(name: "granola import", base: CGSize(width: 620, height: 620)),
        Sheet(name: "granola export guide", base: CGSize(width: 1048, height: 0)),
        Sheet(name: "insights share", base: CGSize(width: 880, height: 530)),
        Sheet(name: "meeting screen source picker", base: CGSize(width: 700, height: 540)),
        Sheet(name: "meeting templates manager", base: CGSize(width: 760, height: 520)),
        Sheet(name: "meeting template editor", base: CGSize(width: 480, height: 420)),
        Sheet(name: "people review minimum", base: CGSize(width: 480, height: 420)),
        Sheet(name: "people review ideal", base: CGSize(width: 560, height: 520)),
        Sheet(name: "time turner setup", base: CGSize(width: 560, height: 490)),
        Sheet(name: "time turner settings", base: CGSize(width: 680, height: 650)),
        Sheet(name: "time turner search", base: CGSize(width: 580, height: 460)),
        Sheet(name: "transcript cleanup presets", base: CGSize(width: 760, height: 560)),
        Sheet(name: "visual memory screen picker", base: CGSize(width: 748, height: 588))
    ]

    /// The smallest content size the dashboard window may have at a factor.
    private func windowMinimum(factor: CGFloat) -> CGSize {
        DashboardWindowLayout.minimumContentSize(factor: factor, visible: Self.visibleFrame)
    }

    /// The dashboard window as it really is at a factor: it opens at `openingWindowContent` and a
    /// zoom step grows it only as far as its own minimum.
    private func presentingWindow(factor: CGFloat) -> CGSize {
        let minimum = windowMinimum(factor: factor)
        return CGSize(
            width: max(Self.openingWindowContent.width, minimum.width),
            height: max(Self.openingWindowContent.height, minimum.height)
        )
    }

    /// The production sizing path for a sheet, kept in one place so every case below follows the
    /// same function the views call.
    private func sheetSize(_ base: CGSize, factor: CGFloat, presenting: CGSize?) -> CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: base, factor: factor,
                                                screen: Self.visibleFrame, presenting: presenting)
    }

    private func fits(_ size: CGSize, in limit: CGSize) -> Bool {
        size.width <= limit.width && size.height <= limit.height
    }

    private func describe(_ size: CGSize) -> String {
        "\(Int(size.width.rounded())) by \(Int(size.height.rounded()))"
    }

    @Test("a sheet that fits the window minimum at actual size still fits it at every zoom step")
    func fitsWindowMinimumWhenItFitsAtActualSize() {
        for sheet in Self.sheets {
            guard fits(sheetSize(sheet.base, factor: 1, presenting: nil), in: windowMinimum(factor: 1)) else {
                continue
            }
            for factor in Self.zoomedFactors {
                let size = sheetSize(sheet.base, factor: factor, presenting: nil)
                let limit = windowMinimum(factor: factor)
                #expect(fits(size, in: limit),
                        "\(sheet.name) is \(describe(size)) at \(factor), over the window minimum \(describe(limit))")
            }
        }
    }

    @Test("a sheet that fits the presenting window at actual size stays inside it when zoomed")
    func fitsPresentingWindowWhenItFitsAtActualSize() {
        for sheet in Self.sheets {
            guard fits(sheetSize(sheet.base, factor: 1, presenting: nil), in: presentingWindow(factor: 1)) else {
                continue
            }
            for factor in Self.zoomedFactors {
                let limit = presentingWindow(factor: factor)
                let size = sheetSize(sheet.base, factor: factor, presenting: limit)
                #expect(fits(size, in: limit),
                        "\(sheet.name) is \(describe(size)) at \(factor), over the presenting window \(describe(limit))")
            }
        }
    }

    @Test("no sheet is smaller at a zoom step than at actual size")
    func neverSmallerThanActualSize() {
        for sheet in Self.sheets {
            let actual = sheetSize(sheet.base, factor: 1, presenting: presentingWindow(factor: 1))
            #expect(actual == sheet.base, "\(sheet.name) is \(describe(actual)), not its base at actual size")
            for factor in Self.zoomedFactors {
                let size = sheetSize(sheet.base, factor: factor, presenting: presentingWindow(factor: factor))
                #expect(size.width >= sheet.base.width && size.height >= sheet.base.height,
                        "\(sheet.name) shrank to \(describe(size)) at \(factor)")
            }
        }
    }

    @MainActor
    final class Seen {
        var size: CGSize?
        var appeared = false
    }

    private struct SheetProbe: View {
        let seen: Seen
        @Environment(\.zoomPresentingContentSize) private var presentingContentSize

        var body: some View {
            Color.clear
                .frame(width: 300, height: 200)
                .onAppear {
                    seen.appeared = true
                    seen.size = presentingContentSize
                }
        }
    }

    private struct SheetHost: View {
        let seen: Seen
        @State private var isPresented = false

        var body: some View {
            Color.clear
                .frame(width: 900, height: 700)
                .onAppear { isPresented = true }
                .sheet(isPresented: $isPresented) { SheetProbe(seen: seen) }
        }
    }

    /// The shape the dashboard uses: an ancestor publishes the window size and a view below it
    /// presents the sheet. Publishing below the presentation would leave the sheet without a value,
    /// so this case fails if the two are ever swapped.
    private struct SheetPresenter: View {
        let seen: Seen

        var body: some View {
            SheetHost(seen: seen)
                .environment(\.zoomPresentingContentSize, CGSize(width: 640, height: 480))
        }
    }

    @Test("a sheet reads the window size an ancestor publishes to the view that presents it")
    func sheetReadsThePublishedWindowSize() {
        _ = NSApplication.shared
        let seen = Seen()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: SheetPresenter(seen: seen))
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        let deadline = Date().addingTimeInterval(5)
        while seen.size == nil && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
        }
        #expect(seen.appeared, "no sheet was presented, so this case proved nothing")
        #expect(seen.size == CGSize(width: 640, height: 480),
                "the sheet read \(String(describing: seen.size)) instead of what the window published")
    }
}
