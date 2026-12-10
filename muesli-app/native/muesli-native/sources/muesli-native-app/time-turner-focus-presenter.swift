// ───────────────────────────────────────────────────────────────
// MODULE: Time Turner Focus Presenter
// ───────────────────────────────────────────────────────────────
import AppKit
import SwiftUI
import MuesliCore
import Observation
import OSLog
import QuartzCore

/// The size an open focus viewer takes. The explorer is built once and reads this instead of a
/// value copied at presentation, so a zoom change reaches it without rebuilding the root view and
/// the reader keeps the moment they are on.
@Observable final class TimeTurnerFocusSize {
    var value: CGSize
    init(_ value: CGSize) { self.value = value }
}

/// Owns focus windows independently of SwiftUI layout and hit testing.
@MainActor final class TimeTurnerFocusPresenter {

    static let shared = TimeTurnerFocusPresenter()
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.muesli", category: "TimeTurnerFocus")
    private var panels: [FocusPanel] = []
    private var closingPanels: [FocusPanel] = []
    private var closeTask: Task<Void, Never>?
    private weak var owner: NSWindow?
    private var observers: [NSObjectProtocol] = []
    /// The viewer the reader is on, kept so a zoom change can reach it without presenting again.
    private struct OpenViewer {
        let host: NSView
        let size: TimeTurnerFocusSize
        let screenFrame: CGRect
        let visibleFrame: CGRect
    }
    private var openViewer: OpenViewer?

    func present(owner: NSWindow?, moment: VisualMemoryItem?, memory: VisualMemoryController, onNavigate: @escaping (Date, Date) -> Void) {
        logger.info("Opening focus viewer; existing windows: \(self.panels.count)")
        finishClosing()
        NSApp.activate(ignoringOtherApps: true)
        // A hidden panel is not a new presentation. Bring the existing viewer back.
        if let panel = panels.first(where: { $0.isViewer }) {
            panels.forEach { $0.alphaValue = 1; $0.ignoresMouseEvents = false; $0.orderFront(nil) }
            panel.makeKeyAndOrderFront(nil)
            panel.orderFrontRegardless()
            return
        }
        self.owner = owner
        logger.info("Owner frame: \(String(describing: owner?.frame), privacy: .public), active: \(NSApp.isActive)")
        guard let target = owner?.screen ?? NSScreen.main else { return }
        for screen in NSScreen.screens {
            let panel = FocusPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            panel.title = "Time Turner"
            panel.isReleasedWhenClosed = false
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = false
            panel.level = .floating
            panel.collectionBehavior = [.fullScreenAuxiliary, .auxiliary]
            panel.onEscape = { [weak self] in self?.close() }
            let isTarget = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber == target.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            panel.isViewer = isTarget
            let available = screen.visibleFrame
            let size = Self.viewerSize(available: available.size, factor: MuesliTheme.zoom.factor)
            let backdrop = FocusBackdropView(frame: NSRect(origin: .zero, size: screen.frame.size))
            backdrop.onDismiss = { [weak self] in self?.close() }
            if isTarget {
                let sizeBox = TimeTurnerFocusSize(size)
                let viewer = MemoryExplorerView(initialMoment: moment, memory: memory, focusedSize: sizeBox,
                    onClose: { [weak self] in self?.close() }, onNavigate: onNavigate)
                let host = NSHostingView(rootView: viewer)
                host.frame = Self.viewerFrame(size: size, screenFrame: screen.frame, visibleFrame: available)
                backdrop.addSubview(host)
                openViewer = OpenViewer(host: host, size: sizeBox,
                                        screenFrame: screen.frame, visibleFrame: available)
            }
            panel.contentView = backdrop
            panel.alphaValue = 1
            panels.append(panel)
            // Child windows inherit the dashboard's Space and Stage Manager set.
            owner?.addChildWindow(panel, ordered: .above)
            panel.setFrame(screen.frame, display: true)
            panel.orderFront(nil)
            if isTarget { panel.makeKeyAndOrderFront(nil); panel.orderFrontRegardless() }
            backdrop.setDimmed(true)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, let viewer = self.panels.first(where: { $0.isViewer }) else { return }
            // Finish ordering after activation and the originating mouse event complete.
            viewer.makeKeyAndOrderFront(nil)
            viewer.orderFrontRegardless()
            self.logger.info("Viewer frame: \(NSStringFromRect(viewer.frame), privacy: .public), visible: \(viewer.isVisible), alpha: \(viewer.alphaValue), active Space: \(viewer.isOnActiveSpace), occlusion: \(viewer.occlusionState.rawValue)")
        }
        for name in [NSApplication.didResignActiveNotification, NSApplication.didChangeScreenParametersNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    // A queued deactivation can arrive after the user has returned.
                    if name != NSApplication.didResignActiveNotification || !NSApp.isActive {
                        self?.close(restoreFocus: false)
                    }
                }
            })
        }
        // A zoom step resizes an open viewer in place. Presenting again would rebuild the explorer
        // and drop the reader back to the moment they opened.
        observers.append(NotificationCenter.default.addObserver(forName: MuesliZoom.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.reflowOpenViewer() }
        })
    }
    /// The size the viewer takes inside a screen's visible area at a zoom. The 320 point floor
    /// stays fixed so a zoomed floor never pushes the viewer past a small screen.
    static func viewerSize(available: CGSize, factor: CGFloat) -> CGSize {
        func scaled(_ points: CGFloat) -> CGFloat { points * factor }
        return CGSize(width: min(scaled(1280), max(320, available.width - scaled(64))),
                      height: min(scaled(900), max(320, available.height - scaled(48))))
    }

    /// The place a viewer of a size takes on a screen. The viewer sits in the middle of the usable
    /// area, and the hosting view counts from the bottom of the screen.
    static func viewerFrame(size: CGSize, screenFrame: CGRect, visibleFrame: CGRect) -> CGRect {
        let centerX = visibleFrame.midX - screenFrame.minX
        let centerY = screenFrame.maxY - visibleFrame.midY
        return CGRect(x: centerX - size.width / 2, y: screenFrame.height - centerY - size.height / 2,
                      width: size.width, height: size.height)
    }

    /// Applies a zoom change to an open viewer: the explorer is told the new size through the box it
    /// reads and the hosting view is re-centred.
    @discardableResult
    static func reflow(viewer host: NSView, size box: TimeTurnerFocusSize,
                       screenFrame: CGRect, visibleFrame: CGRect, factor: CGFloat) -> CGSize {
        let size = viewerSize(available: visibleFrame.size, factor: factor)
        box.value = size
        host.frame = viewerFrame(size: size, screenFrame: screenFrame, visibleFrame: visibleFrame)
        return size
    }

    private func reflowOpenViewer() {
        guard let viewer = openViewer else { return }
        Self.reflow(viewer: viewer.host, size: viewer.size, screenFrame: viewer.screenFrame,
                    visibleFrame: viewer.visibleFrame, factor: MuesliTheme.zoom.factor)
    }

    func close(restoreFocus: Bool = true) {
        guard !panels.isEmpty else { return }
        logger.info("Closing focus viewer")
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        let closing = panels
        panels.removeAll()
        openViewer = nil
        closingPanels = closing
        let previousOwner = owner
        let animate = restoreFocus && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        closing.forEach { panel in
            panel.ignoresMouseEvents = true
            if let backdrop = panel.contentView as? FocusBackdropView {
                // Only the desktop tint fades. The viewer and window never become transparent.
                backdrop.subviews.forEach { $0.isHidden = true }
                backdrop.setDimmed(false, animated: animate)
            }
        }
        if !animate {
            finishClosing()
            if restoreFocus && NSApp.isActive { previousOwner?.makeKeyAndOrderFront(nil) }
            return
        }
        closeTask = Task { @MainActor [weak self, weak previousOwner] in
            do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
            guard let self else { return }
            self.finishClosing()
            if NSApp.isActive && self.panels.isEmpty { previousOwner?.makeKeyAndOrderFront(nil) }
        }
    }

    private func finishClosing() {
        closeTask?.cancel()
        closeTask = nil
        closingPanels.forEach { panel in
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
            panel.close()
        }
        closingPanels.removeAll()
    }

}

final class FocusPanel: NSWindow {
    var isViewer = false
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

/// AppKit owns backdrop hit testing; only clicks outside the hosting view dismiss.
private final class FocusBackdropView: NSView {
    var onDismiss: (() -> Void)?
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }
    func setDimmed(_ dimmed: Bool, animated: Bool = true) {
        guard let layer else { return }
        let target = NSColor.black.withAlphaComponent(dimmed ? 0.20 : 0).cgColor
        let current = layer.presentation()?.backgroundColor ?? layer.backgroundColor
        layer.removeAnimation(forKey: "timeTurnerDimming")
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.backgroundColor = target
        CATransaction.commit()
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let fade = CABasicAnimation(keyPath: "backgroundColor")
        fade.fromValue = current
        fade.toValue = target
        fade.duration = dimmed ? 0.24 : 0.18
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(fade, forKey: "timeTurnerDimming")
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onDismiss?() }
}
