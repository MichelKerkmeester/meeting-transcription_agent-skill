// ───────────────────────────────────────────────────────────────
// MODULE: Recent History Window Controller
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import Foundation
import SwiftUI
import MuesliCore

// MARK: - 2. DASHBOARD PRESENTATION READINESS
struct DashboardPresentationReadiness<Action> {
    private(set) var isReady = false
    private(set) var isInitialLayoutScheduled = false
    private var queuedActions: [Action] = []

    mutating func enqueue(_ action: Action) -> [Action] {
        guard !isReady else { return [action] }
        queuedActions.append(action)
        return []
    }

    mutating func requestInitialLayout() -> Bool {
        guard !isReady, !isInitialLayoutScheduled else { return false }
        isInitialLayoutScheduled = true
        return true
    }

    mutating func completeInitialLayout() -> [Action] {
        isInitialLayoutScheduled = false
        isReady = true
        let actions = queuedActions
        queuedActions.removeAll()
        return actions
    }

    mutating func cancelInitialLayout() {
        isInitialLayoutScheduled = false
    }
}

// MARK: - 3. DASHBOARD WINDOW PRESENTATION
enum DashboardWindowPresentation: Equatable {
    case restored
    case compactMeetingTrailing
}

// MARK: - 4. DASHBOARD WINDOW PLACEMENT
enum DashboardWindowPlacement {
    static func compactTrailingFrame(
        currentFrame: NSRect,
        visibleFrame: NSRect,
        targetFrameWidth: CGFloat
    ) -> NSRect {
        let width = min(targetFrameWidth, visibleFrame.width)
        let height = min(currentFrame.height, visibleFrame.height)
        return NSRect(
            x: visibleFrame.maxX - width,
            y: visibleFrame.maxY - height,
            width: width,
            height: height
        )
    }
}

// MARK: - 5. RECENT HISTORY WINDOW CONTROLLER
@MainActor
final class RecentHistoryWindowController: NSObject, NSWindowDelegate {
    typealias ReadyAction = () -> Void

    private let store: DictationStore
    private let controller: MuesliController
    /// The zoom this window follows. Tests inject an isolated model, so they never touch the live one.
    private let zoom: MuesliZoom
    private var window: NSWindow?
    private var keyMonitor: Any?
    private var presentationReadiness = DashboardPresentationReadiness<ReadyAction>()

    var presentationWindow: NSWindow? {
        window
    }

    init(store: DictationStore, controller: MuesliController, zoom: MuesliZoom = MuesliTheme.zoom) {
        self.store = store
        self.controller = controller
        self.zoom = zoom
        super.init()
        // The View menu changes the zoom through the model; the window follows what the model posts,
        // the same way the onboarding and feedback windows do, so no caller has to remember to push it.
        NotificationCenter.default.addObserver(
            self, selector: #selector(zoomDidChange(_:)),
            name: MuesliZoom.didChangeNotification, object: zoom
        )
    }

    @objc private func zoomDidChange(_ notification: Notification) {
        applyZoom()
    }

    func show(
        whenReady readyAction: ReadyAction? = nil,
        presentation: DashboardWindowPresentation = .restored
    ) {
        if window == nil {
            buildWindow()
        }
        guard let window else { return }
        applyAppearance(to: window)
        controller.syncAppState()
        apply(presentation, to: window)
        if !window.isVisible {
            controller.noteWindowOpened()
        }

        if let readyAction {
            run(presentationReadiness.enqueue(readyAction))
        }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApplication.shared.activate(ignoringOtherApps: true)
        scheduleInitialOrderedLayoutIfNeeded(for: window)
    }

    private func apply(_ presentation: DashboardWindowPresentation, to window: NSWindow) {
        guard presentation == .compactMeetingTrailing else { return }
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouseLocation) }
            ?? window.screen
            ?? NSScreen.main
        guard let screen else { return }

        let currentContentWidth = window.contentRect(forFrameRect: window.frame).width
        let frameChromeWidth = max(0, window.frame.width - currentContentWidth)
        // The window minimum already carries the zoom, so the compact width follows it.
        let targetFrame = DashboardWindowPlacement.compactTrailingFrame(
            currentFrame: window.frame,
            visibleFrame: screen.visibleFrame,
            targetFrameWidth: window.contentMinSize.width + frameChromeWidth
        )
        window.setFrame(targetFrame, display: true, animate: window.isVisible)
    }

    func reload() {
        applyThemeAppearance()
        controller.syncAppState()
    }

    /// Called when the theme preference changes, without rebuilding the window.
    func applyThemeAppearance() {
        guard let window else { return }
        applyAppearance(to: window)
    }

    /// Called after a View menu zoom and when the window changes screen. SwiftUI content follows
    /// the observable zoom by itself; only the AppKit minimum, and the window when it is now too
    /// small, needs a push. Never rebuilds the window or its hosting view.
    func applyZoom() {
        window?.applyZoomedContentMinimum(base: DashboardWindowLayout.baseContentSize, factor: zoom.factor)
    }

    func windowDidChangeScreen(_ notification: Notification) {
        applyZoom()
    }

    /// AppKit owns appearance for both chrome and hosted SwiftUI content. Do not add a
    /// SwiftUI preferredColorScheme override: clearing that preference can leave the
    /// hosting window pinned to its previous theme when returning to System.
    ///
    /// Reads `controller.config` rather than `appState.config`: the latter is assigned during
    /// `syncAppState()`, so reading it here would apply the previous theme whenever the appearance
    /// is refreshed before that assignment.
    private func applyAppearance(to window: NSWindow) {
        window.backgroundColor = MuesliTheme.backgroundDeepNSColor
        let name = controller.config.appearanceMode.appearanceName
        if window.appearance?.name != name {
            window.appearance = name.flatMap { NSAppearance(named: $0) }
        }
    }

    func close() {
        window?.close()
    }

    func updateBackendLabel() {
        controller.syncAppState()
    }

    func windowWillClose(_ notification: Notification) {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        controller.noteWindowClosed()
    }

    private func buildWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 180, y: 140, width: 1120, height: 790),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = AppIdentity.displayName
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentMinSize = NSSize(
            width: DashboardWindowLayout.minimumContentWidth,
            height: DashboardWindowLayout.minimumContentHeight
        )
        // Opaque titlebar: with .fullSizeContentView a transparent titlebar
        // renders the system chrome material over the detail column, and that
        // material follows the OS theme rather than the app's (dark strip with
        // OS dark + app light). An opaque titlebar resolves against the
        // window's own appearance and background color, which we control.
        window.titlebarAppearsTransparent = false
        window.titleVisibility = .hidden
        window.backgroundColor = MuesliTheme.backgroundDeepNSColor
        applyAppearance(to: window)

        let rootView = DashboardRootView(
            appState: controller.appState,
            controller: controller
        )
        window.contentView = NSHostingView(rootView: rootView)

        self.window = window
        // A zoom saved by an earlier launch raises the minimum before the window first shows.
        applyZoom()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Shift-Command F arrives as a capital F, and it has to reach the same decision
            // as the plain shortcut does.
            guard let self,
                  event.modifierFlags.contains(.command),
                  event.charactersIgnoringModifiers?.lowercased() == "f" else {
                return event
            }
            let appState = self.controller.appState
            // A meeting with nothing to find leaves the shortcut on global search, so the key
            // always opens a search field somewhere.
            var meetingOpen = false
            if appState.selectedTab == .meetings, case .document(let id) = appState.meetingsNavigationState,
               let meeting = self.controller.meeting(id: id) {
                meetingOpen = TranscriptFind.offersFind(status: meeting.status, transcript: meeting.rawTranscript)
            }
            switch TranscriptFind.commandFTarget(meetingOpen: meetingOpen, shift: event.modifierFlags.contains(.shift)) {
            case .transcriptFind:
                appState.transcriptFindRequest += 1
            case .globalSearch:
                appState.focusSearchField = true
            }
            return nil
        }
    }

    private func scheduleInitialOrderedLayoutIfNeeded(for window: NSWindow) {
        guard presentationReadiness.requestInitialLayout() else { return }

        DispatchQueue.main.async { [weak self, weak window] in
            guard let self else { return }
            guard let window, self.window === window else {
                self.presentationReadiness.cancelInitialLayout()
                return
            }

            // An ordered AppKit window can report isVisible == false while a
            // different full-screen Space is active. Its hosting hierarchy is
            // still ready for layout, and feature UI must not wait on occlusion.
            window.contentView?.layoutSubtreeIfNeeded()
            window.contentView?.displayIfNeeded()
            let actions = self.presentationReadiness.completeInitialLayout()
            self.run(actions)
        }
    }

    private func run(_ actions: [ReadyAction]) {
        for action in actions {
            action()
        }
    }
}
