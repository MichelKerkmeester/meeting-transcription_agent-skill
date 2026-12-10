// ───────────────────────────────────────────────────────────────
// MODULE: Feedback Capture Window Controller
// ───────────────────────────────────────────────────────────────
import AppKit
import SwiftUI

@MainActor
final class FeedbackCaptureWindowController: NSObject, NSWindowDelegate {
    /// Unzoomed. The SwiftUI minimum keeps it; the AppKit minimum scales it with the zoom.
    private static let baseContentMinimum = CGSize(width: 540, height: 400)
    /// Unzoomed design size. The window opens at the zoomed form of it, because the zoomed minimum
    /// is smaller than that, and starting from the design size would leave the content laid out at
    /// the zoom factor in a window only as wide as its zoomed minimum.
    static let baseContentSize = CGSize(width: 760, height: 560)

    /// The content size the window opens at, clamped to the screen and never below the design size.
    static func initialContentSize(factor: CGFloat, visible: CGSize?) -> CGSize {
        MuesliZoomWindowSizing.contentSize(base: baseContentSize, factor: factor, visible: visible)
    }

    private let controller: FeedbackCaptureController
    private var window: NSWindow?
    init(controller: FeedbackCaptureController) {
        self.controller = controller
        super.init()
        // The window opens from the main window, so it follows the same zoom while it is open.
        NotificationCenter.default.addObserver(
            self, selector: #selector(zoomDidChange(_:)),
            name: MuesliZoom.didChangeNotification, object: MuesliTheme.zoom
        )
    }
    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
    }
    func windowDidChangeScreen(_ notification: Notification) {
        applyZoom()
    }
    @objc private func zoomDidChange(_ notification: Notification) {
        applyZoom()
    }
    private func applyZoom() {
        window?.applyZoomedContentMinimum(base: Self.baseContentMinimum)
    }
    func show(id: String?) {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.baseContentSize),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Vidshot captures"
            window.contentMinSize = NSSize(width: 540, height: 400)
            window.isReleasedWhenClosed = false
            window.delegate = self
            self.window = window
            // Only the first open takes the zoomed size: a window the user has resized keeps it.
            window.setContentSize(Self.initialContentSize(
                factor: MuesliTheme.zoom.factor, visible: (window.screen ?? NSScreen.main)?.visibleFrame.size))
            applyZoom()
            window.center()
        }
        let hosting = NSHostingView(rootView: FeedbackCaptureView(controller: controller, selectedID: id)
            .frame(minWidth: 540, minHeight: 400))
        hosting.sizingOptions = [.minSize]
        window?.contentView = hosting
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
