// ───────────────────────────────────────────────────────────────
// MODULE: Feedback Capture Window Controller
// ───────────────────────────────────────────────────────────────
import AppKit
import SwiftUI

@MainActor
final class FeedbackCaptureWindowController: NSObject, NSWindowDelegate {
    /// Unzoomed. The SwiftUI minimum keeps it; the AppKit minimum scales it with the zoom.
    private static let baseContentMinimum = CGSize(width: 540, height: 400)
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
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Vidshot captures"
            window.contentMinSize = NSSize(width: 540, height: 400)
            window.isReleasedWhenClosed = false
            window.delegate = self
            self.window = window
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
