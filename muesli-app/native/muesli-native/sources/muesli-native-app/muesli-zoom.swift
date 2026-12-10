// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Zoom
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import Foundation
import Observation

// MARK: - 2. ZOOM STEP
/// The fixed zoom ladder of the main window, in percent.
enum MuesliZoomStep: Int, CaseIterable, Comparable {
    case percent67 = 67, percent75 = 75, percent80 = 80, percent90 = 90, percent100 = 100
    case percent110 = 110, percent125 = 125, percent150 = 150, percent175 = 175, percent200 = 200

    static let actualSize = MuesliZoomStep.percent100

    /// 100 / 100 is exactly 1.0 in binary floating point, so `size * factor == size` bit for bit
    /// at actual size. Never round a factor: rounding would move 1.25 or 2.5 point literals.
    var factor: CGFloat { CGFloat(rawValue) / 100 }
    var larger: MuesliZoomStep? { Self.allCases.first { $0 > self } }
    var smaller: MuesliZoomStep? { Self.allCases.last { $0 < self } }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

// MARK: - 3. ZOOM MODEL
/// Local presentation only, like the sidebar order: kept in UserDefaults, never in config.json.
/// Mutated on the main thread by the View menu. Not main-actor isolated, so the nonisolated theme
/// functions can read it, the same as `MuesliThemeAppearance`.
@Observable
final class MuesliZoom {
    static let preferenceKey = "dashboard.zoom.v1"
    /// Posted after a step change, with the model as the object. SwiftUI follows the observable
    /// step by itself; AppKit windows that size themselves from the zoom listen for this.
    static let didChangeNotification = Notification.Name("MuesliZoomDidChange")

    private(set) var step: MuesliZoomStep
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // A missing or non-numeric value reads as 0, and an unknown value is not on the ladder,
        // so each of them opens at actual size.
        step = MuesliZoomStep(rawValue: defaults.integer(forKey: Self.preferenceKey)) ?? .actualSize
    }

    var factor: CGFloat { step.factor }
    var canZoomIn: Bool { step.larger != nil }
    var canZoomOut: Bool { step.smaller != nil }
    var isActualSize: Bool { step == .actualSize }

    func zoomIn() { if let next = step.larger { set(next) } }
    func zoomOut() { if let next = step.smaller { set(next) } }
    func reset() { set(.actualSize) }

    func set(_ newStep: MuesliZoomStep) {
        guard newStep != step else { return }
        step = newStep
        defaults.set(newStep.rawValue, forKey: Self.preferenceKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}

// MARK: - 4. ZOOMED WINDOW SIZES
enum MuesliZoomWindowSizing {
    /// A zoomed window may claim at most this share of the screen's visible frame, so a laptop
    /// screen at 200% still leaves room around the window.
    static let screenShare: CGFloat = 0.9

    /// The pixel budget of a preview decode, grown by the zoom so a preview drawn larger is
    /// decoded at the size it is drawn and stays sharp. Never below the base, so actual size and
    /// every smaller step decode exactly as before.
    static func zoomedPixelBudget(_ base: CGFloat, factor: CGFloat) -> CGFloat {
        base * max(1, factor)
    }

    /// The zoomed size of a window's content, clamped to the screen. Never below the base, so it
    /// is the base at actual size and at every smaller step, on any screen.
    static func contentSize(base: CGSize, factor: CGFloat, visible: CGSize?) -> CGSize {
        clamped(base: base, factor: factor,
                widthLimit: screenLimit(visible?.width), heightLimit: screenLimit(visible?.height))
    }

    /// The zoomed size of a sheet's content, clamped to the screen and to the window that presents
    /// it. A sheet hangs from that window and cannot escape it, and the window is often smaller
    /// than the screen, so the screen alone would let a zoomed sheet hang over the edge of the
    /// window it belongs to. Never below the base, so a sheet keeps its actual-size size even in a
    /// window narrower than the sheet.
    static func sheetContentSize(base: CGSize, factor: CGFloat,
                                 screen: CGSize?, presenting: CGSize?) -> CGSize {
        clamped(base: base, factor: factor,
                widthLimit: tighter(screenLimit(screen?.width), presenting?.width),
                heightLimit: tighter(screenLimit(screen?.height), presenting?.height))
    }

    private static func screenLimit(_ length: CGFloat?) -> CGFloat? {
        length.map { $0 * screenShare }
    }

    /// The smaller of two limits, where nil means unbounded.
    private static func tighter(_ limit: CGFloat?, _ other: CGFloat?) -> CGFloat? {
        switch (limit, other) {
        case let (limit?, other?): return min(limit, other)
        case let (limit?, nil): return limit
        case let (nil, other?): return other
        case (nil, nil): return nil
        }
    }

    private static func clamped(base: CGSize, factor: CGFloat,
                                widthLimit: CGFloat?, heightLimit: CGFloat?) -> CGSize {
        func axis(_ base: CGFloat, _ limit: CGFloat?) -> CGFloat {
            let zoomed = base * factor
            return max(base, limit.map { min(zoomed, $0) } ?? zoomed)
        }
        return CGSize(width: axis(base.width, widthLimit), height: axis(base.height, heightLimit))
    }
}

extension NSWindow {
    /// Raises `contentMinSize` to the zoomed minimum and grows the window when it is smaller,
    /// keeping its top edge and staying on the visible screen. At actual size the minimum is the
    /// base and the frame is left alone.
    @MainActor
    func applyZoomedContentMinimum(base: CGSize, factor: CGFloat = MuesliTheme.zoom.factor) {
        let visible = (screen ?? NSScreen.main)?.visibleFrame
        let minimum = MuesliZoomWindowSizing.contentSize(base: base, factor: factor, visible: visible?.size)
        contentMinSize = minimum
        let content = contentRect(forFrameRect: frame)
        guard content.width < minimum.width || content.height < minimum.height else { return }
        var grown = content
        grown.size = CGSize(width: max(content.width, minimum.width), height: max(content.height, minimum.height))
        // The top edge stays where it was, as a browser window does when its content grows.
        grown.origin.y = content.maxY - grown.height
        var target = frameRect(forContentRect: grown)
        if let visible {
            target.origin.x = min(max(target.origin.x, visible.minX), visible.maxX - target.width)
            target.origin.y = max(target.origin.y, visible.minY)
        }
        setFrame(target, display: true, animate: false)
    }
}
