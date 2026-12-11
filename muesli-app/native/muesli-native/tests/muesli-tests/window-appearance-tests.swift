// ───────────────────────────────────────────────────────────────
// MODULE: Window Appearance Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
import TelemetryDeck
@testable import MuesliNativeApp

@MainActor
@Suite("WindowAppearance", .serialized)
struct WindowAppearanceTests {

    @Test("Sidebar order restores defaults, removes unknown/duplicate IDs and appends new tabs")
    func sidebarOrderRecovery() {
        #expect(SidebarOrder.tabs(from: "") == SidebarOrder.defaults)
        let restored = SidebarOrder.tabs(from: "settings,retired,meetingChat,meetingChat")
        #expect(Array(restored.prefix(2)) == [.meetingChat, .timeline])
        #expect(restored.count == SidebarOrder.defaults.count)
        #expect(Set(restored.map(\.rawValue)).count == restored.count)
        #expect(SidebarOrder.tabs(from: SidebarOrder.encode(restored)) == restored)
    }

    @Test("Time Turner joins saved sidebar orders without losing existing positions")
    func timeTurnerSidebarRestoration() {
        let legacy = "meetingChat,timeline,dictations,meetings,insights,dictionary"
        let restored = SidebarOrder.tabs(from: legacy)
        #expect(Array(restored.suffix(3)) == [.timeTurner, .vidshots, .people])
        #expect(SidebarOrder.encode(Array(restored.dropLast(3))) == "meetingChat,timeline,dictations,meetings,dictionary")
        #expect(!restored.contains(.insights))
        let moved = SidebarOrder.inserting(.timeTurner, relativeTo: .timeline, after: true, in: legacy)
        #expect(Array(SidebarOrder.tabs(from: moved).prefix(3)) == [.meetingChat, .timeline, .timeTurner])
        #expect(DashboardTab.timeTurner.sidebarLabel == "Time Turner")
    }

    @Test("Sidebar moves work in both directions while excluding fixed utility tabs")
    func sidebarOrderMoves() {
        let first = SidebarOrder.moving(.dictionary, to: .timeline, in: "")
        #expect(SidebarOrder.tabs(from: first).first == .dictionary)
        let last = SidebarOrder.moving(.dictionary, to: .meetingChat, in: first)
        #expect(SidebarOrder.tabs(from: last).last == .dictionary)
        #expect(SidebarOrder.tabs(from: last) == SidebarOrder.defaults)
        #expect(SidebarOrder.moving(.meetings, to: .meetings, in: last) == last)
    }

    @Test("Sidebar insertion matches the displayed before or after boundary")
    func sidebarInsertionBoundaries() {
        let before = SidebarOrder.inserting(.dictionary, relativeTo: .dictations, after: false, in: "")
        #expect(Array(SidebarOrder.tabs(from: before).prefix(4)) == [.timeline, .timeTurner, .dictionary, .dictations])
        let after = SidebarOrder.inserting(.timeline, relativeTo: .dictations, after: true, in: "")
        #expect(Array(SidebarOrder.tabs(from: after).prefix(3)) == [.timeTurner, .dictations, .timeline])
        #expect(SidebarOrder.inserting(.settings, relativeTo: .timeline, after: false, in: "") == "")
        #expect(SidebarOrder.inserting(.timeline, relativeTo: .about, after: true, in: "") == "")
    }

    @Test("Sidebar ordering persists in an isolated local preference domain")
    func sidebarOrderPersistence() throws {
        let suite = "muesli.sidebar.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = SidebarOrder.moving(.meetingChat, to: .timeline, in: "")
        defaults.set(saved, forKey: SidebarOrder.preferenceKey)
        let reopened = try #require(UserDefaults(suiteName: suite))
        #expect(SidebarOrder.tabs(from: reopened.string(forKey: SidebarOrder.preferenceKey) ?? "").first == .meetingChat)
        defaults.removeObject(forKey: SidebarOrder.preferenceKey)
        #expect(SidebarOrder.tabs(from: defaults.string(forKey: SidebarOrder.preferenceKey) ?? "") == SidebarOrder.defaults)
    }

    @Test("the theme draws its dark values whatever the system appearance")
    func themeDrawsItsDarkValues() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try #require(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let background = MuesliTheme.backgroundDeepNSColor.usingColorSpace(.sRGB)!
                func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
                let resolved = (channel(background.redComponent) << 16)
                    | (channel(background.greenComponent) << 8)
                    | channel(background.blueComponent)
                #expect(resolved == MuesliTheme.backgroundDeepHex,
                        "backgroundDeep resolved \(String(format: "%06X", resolved)) in \(name.rawValue)")

                // The accent is Raycast's neutral Mist, so it carries no hue in either appearance.
                let accent = NSColor(MuesliTheme.defaultAccent).usingColorSpace(.sRGB)!
                #expect(abs(accent.blueComponent - accent.redComponent) < 0.01)
                #expect(abs(accent.greenComponent - accent.redComponent) < 0.01)
            }
        }
        #expect(MuesliTheme.appKitAppearanceName == .darkAqua)
    }

    @Test("switches show Ash and primary actions show Mist")
    func neutralAccentDrivesActions() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))
        appearance.performAsCurrentDrawingAppearance {
            func resolved(_ color: Color) -> Int {
                let c = NSColor(color).usingColorSpace(.sRGB)!
                func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
                return (channel(c.redComponent) << 16) | (channel(c.greenComponent) << 8) | channel(c.blueComponent)
            }
            #expect(resolved(MuesliTheme.toggleAccent) == MuesliTheme.toggleAccentHex)
            #expect(resolved(MuesliTheme.accent) == MuesliTheme.defaultAccentHex)
        }
    }

    @Test("the live dashboard always takes the dark appearance")
    func liveDashboardTakesTheDarkAppearance() async throws {
        let app = NSApplication.shared
        let originalAppearance = app.appearance
        defer { app.appearance = originalAppearance }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = DictationStore(databaseURL: directory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store, configStore: makeTestConfigStore(supportDirectory: directory))
        // Avoid the Timeline's first-run bridge onboarding and its telemetry in this UI fixture.
        controller.appState.selectedTab = .shortcuts
        let dashboard = RecentHistoryWindowController(store: store, controller: controller)
        dashboard.show()
        defer { dashboard.close() }
        let window = try #require(dashboard.presentationWindow)
        // A user whose system runs light still gets the dark theme.
        app.appearance = NSAppearance(named: .aqua)
        dashboard.applyThemeAppearance()
        // Let SwiftUI commit its appearance preferences to the actual hosting window.
        try await Task.sleep(for: .milliseconds(200))
        window.contentView?.layoutSubtreeIfNeeded()
        #expect(window.appearance?.name == .darkAqua)
        #expect(window.contentView?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
    }

    @Test("settings breakpoint preserves native editor focus selection and undo")
    func settingsBreakpointPreservesEditor() async throws {
        _ = NSApplication.shared
        let state = SettingsEditorLayoutState()
        let host = NSHostingView(rootView: SettingsEditorLayoutHarness(state: state))
        host.frame = NSRect(x: 0, y: 0, width: 700, height: 200)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        let editor = try #require(state.editor)
        editor.allowsUndo = true
        editor.undoManager?.groupsByEvent = false
        editor.undoManager?.beginUndoGrouping()
        editor.insertText("Endpoint draft", replacementRange: NSRange(location: 0, length: 0))
        editor.undoManager?.endUndoGrouping()
        let selection = NSRange(location: 2, length: 5)
        editor.setSelectedRange(selection)
        #expect(window.makeFirstResponder(editor))
        #expect(editor.undoManager?.canUndo == true)
        for stacked in [true, false, true] {
            state.stacked = stacked
            host.frame.size.width = stacked ? 420 : 700
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(100))
            #expect(state.creationCount == 1)
            #expect(state.editor === editor)
            #expect(window.firstResponder === editor)
            #expect(editor.selectedRange() == selection)
            #expect(editor.string == "Endpoint draft")
            #expect(editor.undoManager?.canUndo == true)
        }
        editor.undoManager?.undo()
        #expect(editor.string.isEmpty)
    }

    @Test("dashboard can shrink beside a call window")
    func dashboardUsesCompactMinimumWidth() {
        #expect(DashboardWindowLayout.minimumContentWidth == 520)
        #expect(DashboardWindowLayout.minimumContentWidth < 900)
        #expect(DashboardWindowLayout.minimumContentHeight == 600)
    }

    @Test("menu bar meeting placement uses the top-right of the active display")
    func menuBarMeetingPlacementUsesTopRightOfDisplay() {
        let visibleFrame = NSRect(x: -1920, y: 23, width: 1920, height: 1057)
        let frame = DashboardWindowPlacement.compactTrailingFrame(
            currentFrame: NSRect(x: 180, y: 140, width: 1120, height: 790),
            visibleFrame: visibleFrame,
            targetFrameWidth: DashboardWindowLayout.minimumContentWidth
        )

        #expect(frame.maxX == visibleFrame.maxX)
        #expect(frame.maxY == visibleFrame.maxY)
        #expect(frame.width == DashboardWindowLayout.minimumContentWidth)
        #expect(frame.height == 790)
    }

    @Test("menu bar meeting placement stays inside a smaller display")
    func menuBarMeetingPlacementClampsToDisplay() {
        let visibleFrame = NSRect(x: 0, y: 25, width: 500, height: 575)
        let frame = DashboardWindowPlacement.compactTrailingFrame(
            currentFrame: NSRect(x: 100, y: 100, width: 1120, height: 790),
            visibleFrame: visibleFrame,
            targetFrameWidth: DashboardWindowLayout.minimumContentWidth
        )

        #expect(frame == visibleFrame)
    }

    @Test("compact quick notes hides the sidebar only for an open meeting")
    func compactQuickNotesPresentationPolicy() {
        #expect(DashboardWindowLayout.usesCompactQuickNotes(width: 520, hasOpenMeeting: true))
        #expect(!DashboardWindowLayout.usesCompactQuickNotes(width: 600, hasOpenMeeting: true))
        #expect(!DashboardWindowLayout.usesCompactQuickNotes(width: 520, hasOpenMeeting: false))
    }

    @Test("persistent chat keeps its native editor and draft across browsing destinations")
    func persistentChatPreservesEditorAcrossTabs() async throws {
        let telemetry = TelemetryDeck.Config(appID: "00000000-0000-0000-0000-000000000000")
        telemetry.analyticsDisabled = true
        TelemetryDeck.initialize(config: telemetry)
        let support = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = DictationStore(databaseURL: support.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: .temporaryDirectory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store, configStore: makeTestConfigStore(supportDirectory: support)
        )
        let coordinator = controller.meetingChatCoordinator
        let undoIdentity = coordinator.composerUndoIdentity
        let scope = coordinator.scope
        let host = NSHostingView(rootView: DashboardRootView(appState: controller.appState, controller: controller))
        host.frame = NSRect(x: 0, y: 0, width: 1100, height: 790)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }

        func editors(in view: NSView) -> [NSTextView] {
            let own = (view as? NSTextView).map { $0.identifier?.rawValue == "meeting-chat-editor" ? [$0] : [] } ?? []
            return own + view.subviews.flatMap { editors(in: $0) }
        }
        for _ in 0..<50 {
            host.layoutSubtreeIfNeeded()
            if !editors(in: host).isEmpty { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        let original = try #require(editors(in: host).first)
        #expect(original.string.isEmpty)
        window.makeFirstResponder(original)
        original.insertText("A draft that follows navigation", replacementRange: NSRange(location: 0, length: 0))
        original.breakUndoCoalescing()
        original.insertText("!", replacementRange: NSRange(location: original.string.utf16.count, length: 0))
        original.breakUndoCoalescing()
        original.setSelectedRange(NSRange(location: 5, length: 3))
        for tab in [DashboardTab.dictations, .meetings, .timeline] {
            controller.appState.selectedTab = tab
            for _ in 0..<5 {
                await Task.yield()
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(10))
            }
            let current = editors(in: host)
            #expect(current.count == 1)
            #expect(current.first === original)
            #expect(original.string == "A draft that follows navigation!")
            #expect(original.selectedRange() == NSRange(location: 5, length: 3))
            #expect(coordinator.composerUndoIdentity == undoIdentity)
            #expect(coordinator.scope == scope)
        }
        let undo = try #require(original.undoManager)
        #expect(undo.canUndo)
        undo.undo()
        // Undo completion must update both native text and the sendable draft.
        for _ in 0..<10 {
            if coordinator.composerDraft.isEmpty { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(original.string.isEmpty)
        #expect(coordinator.composerDraft.isEmpty)
        undo.redo()
        #expect(original.string == "A draft that follows navigation!")
        #expect(coordinator.composerDraft == "A draft that follows navigation!")
        coordinator.composerDraft = ""
        window.makeFirstResponder(nil)
        for _ in 0..<5 {
            await Task.yield()
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(editors(in: host).first === original)
        #expect(original.string.isEmpty)
        controller.appState.selectedTab = .meetingChat
        for _ in 0..<5 {
            await Task.yield()
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(editors(in: host).count == 1)
        #expect(editors(in: host).first?.string == "")
    }

    @Test("dashboard renders one working custom sidebar toggle")
    func dashboardRendersOneWorkingSidebarToggle() {
        var actionCount = 0
        let expandedControl = SidebarToggleButton(isCollapsed: false) {
            actionCount += 1
        }
        let expandedRenderer = ImageRenderer(content: expandedControl)
        expandedRenderer.proposedSize = ProposedViewSize(width: 36, height: 36)

        #expect(expandedControl.accessibilityTitle == "Collapse sidebar")
        #expect(expandedRenderer.nsImage != nil)

        expandedControl.action()
        #expect(actionCount == 1)

        let collapsedControl = SidebarToggleButton(isCollapsed: true) {}
        let collapsedRenderer = ImageRenderer(content: collapsedControl)
        collapsedRenderer.proposedSize = ProposedViewSize(width: 36, height: 36)

        #expect(collapsedControl.accessibilityTitle == "Expand sidebar")
        #expect(collapsedRenderer.nsImage != nil)
    }

    @Test("meeting header chooses its compact layout at a constrained width")
    func meetingHeaderRendersCompactControls() {
        let selection = LayoutSelectionRecorder()
        let content =
            ResponsiveHorizontalLayout(
                wideIdentifier: "meeting.header.wide",
                compactIdentifier: "meeting.header.compact"
            ) {
                LayoutSelectionProbe(name: "wide", width: 600, recorder: selection)
            } compact: {
                LayoutSelectionProbe(name: "compact", width: 100, recorder: selection)
            }
            .frame(width: 360, height: DashboardWindowLayout.minimumContentHeight)
        let renderer = ImageRenderer(content: content)
        renderer.proposedSize = ProposedViewSize(
            width: 360,
            height: DashboardWindowLayout.minimumContentHeight
        )

        #expect(renderer.nsImage != nil)

        #expect(selection.names == ["compact"])
    }

    @Test("compact formatting follows editable note-taking workflows")
    func compactFormattingPolicy() {
        #expect(CompactMeetingFormattingPolicy.showsFormattingControls(for: .recording, isPreparing: false))
        #expect(!CompactMeetingFormattingPolicy.showsFormattingControls(for: .recording, isPreparing: true))
        #expect(CompactMeetingFormattingPolicy.showsFormattingControls(for: .noteOnly, isPreparing: false))
        #expect(!CompactMeetingFormattingPolicy.showsFormattingControls(for: .failed, isPreparing: false))
        #expect(!CompactMeetingFormattingPolicy.showsFormattingControls(for: .processing, isPreparing: false))
        #expect(!CompactMeetingFormattingPolicy.showsFormattingControls(for: .completed, isPreparing: false))
    }

    @Test("compact threshold preserves dashboard detail identity")
    func compactThresholdPreservesDashboardDetailIdentity() async {
        let presentation = DashboardLayoutPresentation()
        let lifecycle = DashboardDetailLifecycleRecorder()
        let hostingView = NSHostingView(
            rootView: DashboardLayoutIdentityHarness(
                presentation: presentation,
                lifecycle: lifecycle
            )
        )
        hostingView.frame = NSRect(
            origin: .zero,
            size: NSSize(width: 700, height: DashboardWindowLayout.minimumContentHeight)
        )
        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView

        hostingView.layoutSubtreeIfNeeded()
        #expect(await waitForAppearance(lifecycle))
        #expect(lifecycle.appearanceCount == 1)
        #expect(lifecycle.disappearanceCount == 0)

        presentation.usesCompactQuickNotes = true
        hostingView.frame.size.width = DashboardWindowLayout.minimumContentWidth
        hostingView.layoutSubtreeIfNeeded()
        await Task.yield()

        #expect(lifecycle.appearanceCount == 1)
        #expect(lifecycle.disappearanceCount == 0)

        presentation.usesCompactQuickNotes = false
        hostingView.frame.size.width = 700
        hostingView.layoutSubtreeIfNeeded()
        await Task.yield()

        #expect(lifecycle.appearanceCount == 1)
        #expect(lifecycle.disappearanceCount == 0)
    }

    private func waitForAppearance(_ lifecycle: DashboardDetailLifecycleRecorder) async -> Bool {
        for _ in 0..<50 {
            if lifecycle.appearanceCount > 0 {
                return true
            }
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(10))
        }
        return lifecycle.appearanceCount > 0
    }

    @Test("the sidebar keeps its leading edge in the window as the window, the zoom and its content change")
    func sidebarLeadingEdgeStaysInWindow() async {
        let presentation = SidebarWidthPresentation()
        let recorder = SidebarEdgeRecorder()
        let hostingView = NSHostingView(rootView: SidebarWidthHarness(presentation: presentation, recorder: recorder))
        hostingView.frame = NSRect(origin: .zero, size: NSSize(width: 1516, height: 800))
        let window = NSWindow(contentRect: hostingView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hostingView
        defer { window.contentView = nil }

        // Window widths a person moves through, the column at actual size, a zoom step up and
        // down, collapsed and expanded again, and content wider than the column: a row that
        // will not shrink once pushed a centered column 72 points off the window's left edge.
        let steps: [(window: CGFloat, sidebar: CGFloat, content: CGFloat)] = [
            (1516, 240, 240), (1516, 240, 384), (1225, 240, 240), (1516, 300, 300), (1100, 300, 444),
            (1516, 216, 216), (1516, 68, 68), (1516, 68, 120), (1516, 240, 240), (2200, 240, 384),
        ]
        for step in steps {
            presentation.width = step.sidebar
            presentation.contentWidth = step.content
            hostingView.setFrameSize(NSSize(width: step.window, height: 800))
            window.setContentSize(NSSize(width: step.window, height: 800))
            for _ in 0..<10 {
                hostingView.layoutSubtreeIfNeeded()
                await Task.yield()
                try? await Task.sleep(for: .milliseconds(10))
            }
            let label = "window \(step.window), column \(step.sidebar), content \(step.content)"
            #expect(abs(recorder.frame.minX) < 0.5, "\(label): content starts at \(recorder.frame.minX)")
            // The detail starts after the column and its one point hairline, whatever the content asked for.
            #expect(abs(recorder.detailMinX - (step.sidebar + 1)) < 0.5, "\(label): the detail starts at \(recorder.detailMinX)")
        }
    }

    @Test("expanded sidebar fits the window when the folder tree is taller than it")
    func expandedSidebarScrollsLongFolderTree() {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-sidebar-test-\(UUID().uuidString)", isDirectory: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try? store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: FileManager.default.temporaryDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: supportDirectory)
        )
        // 40 visible folder rows are far taller than the minimum window.
        controller.appState.folders = (1...40).map { index in
            MeetingFolder(id: Int64(index), name: "Folder \(index)", createdAt: "2026-01-01T00:00:00Z")
        }

        let height = DashboardWindowLayout.minimumContentHeight
        let hostingController = NSHostingController(
            rootView: SidebarView(appState: controller.appState, controller: controller)
        )
        let fitted = hostingController.sizeThatFits(in: NSSize(width: 260, height: height))

        // Without a scroll container the stack cannot shrink below the height
        // of every row, so it reports far more than the window offers.
        #expect(fitted.height <= height)
    }

    @Test("dashboard wires the production sidebar toggle and compact meeting header")
    func dashboardWiresProductionSidebarAndCompactMeetingComposition() async {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-window-test-\(UUID().uuidString)", isDirectory: true)
        let databaseURL = supportDirectory.appendingPathComponent("muesli.db")
        let store = DictationStore(databaseURL: databaseURL)
        try? store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: FileManager.default.temporaryDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: supportDirectory)
        )
        let meeting = MeetingRecord(
            id: 42,
            title: "Compact Header Test",
            startTime: ISO8601DateFormatter().string(from: Date()),
            durationSeconds: 0,
            rawTranscript: "",
            formattedNotes: "",
            wordCount: 0,
            folderID: nil,
            status: .recording
        )
        controller.appState.selectedTab = .meetings
        controller.appState.selectedMeetingID = meeting.id
        controller.appState.selectedMeetingRecord = meeting
        controller.appState.meetingsNavigationState = .document(meeting.id)

        let sidebarPresentation = DashboardSidebarPresentation()
        let rootView = DashboardRootView(
            appState: controller.appState,
            controller: controller,
            sidebarPresentation: sidebarPresentation
        )
        let productionSidebar = rootView.sidebarView
        #expect(!productionSidebar.isCollapsed)
        #expect(SidebarToggleButton.accessibilityIdentifier == "dashboard.sidebar.toggle")

        productionSidebar.onToggleCollapsed()
        #expect(sidebarPresentation.isCollapsed)
        #expect(rootView.sidebarView.isCollapsed)

        // The dashboard nests hosted platform views, so an ImageRenderer tears their graphs down
        // outside a SwiftUI update when it is released. A real window owns that teardown.
        let size = NSSize(
            width: DashboardWindowLayout.minimumContentWidth,
            height: DashboardWindowLayout.minimumContentHeight
        )
        let image = await renderInWindow(rootView, size: size)
        #expect(image != nil)
        #expect(image?.size.width == DashboardWindowLayout.minimumContentWidth)
        #expect(image?.size.height == DashboardWindowLayout.minimumContentHeight)
    }

    @Test("dashboard renders the People page in a window")
    func dashboardRendersPeoplePage() async throws {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-window-test-\(UUID().uuidString)", isDirectory: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: FileManager.default.temporaryDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: supportDirectory)
        )
        controller.appState.selectedTab = .people
        let rootView = DashboardRootView(appState: controller.appState, controller: controller)

        let image = await renderInWindow(rootView, size: NSSize(width: 1100, height: 790))

        #expect(image?.size.width == 1100)
        #expect(image?.size.height == 790)
    }

    /// Hosts a view in a borderless window, lets SwiftUI settle, and returns a bitmap of it.
    /// The window is emptied before it returns, so the hosted graph is torn down by AppKit.
    private func renderInWindow<Content: View>(_ content: Content, size: NSSize) async -> NSBitmapImageRep? {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: content)
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(20))
        }
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

}

@MainActor
private final class LayoutSelectionRecorder {
    var names: [String] = []
}

private struct LayoutSelectionProbe: View {
    let name: String
    let width: CGFloat
    let recorder: LayoutSelectionRecorder

    var body: some View {
        Color.clear
            .frame(width: width, height: 40)
            .onAppear { recorder.names.append(name) }
    }
}

@MainActor
@Observable
private final class DashboardLayoutPresentation {
    var usesCompactQuickNotes = false
}

@MainActor
private final class DashboardDetailLifecycleRecorder {
    var appearanceCount = 0
    var disappearanceCount = 0
}

private struct DashboardLayoutIdentityHarness: View {
    let presentation: DashboardLayoutPresentation
    let lifecycle: DashboardDetailLifecycleRecorder

    var body: some View {
        DashboardContentLayout(
            usesCompactQuickNotes: presentation.usesCompactQuickNotes
        ) {
            Color.clear
                .frame(minWidth: 240, idealWidth: 260, maxWidth: 300)
        } detail: {
            DashboardDetailIdentityProbe(lifecycle: lifecycle)
        }
    }
}

@MainActor
@Observable
private final class SidebarWidthPresentation {
    var width: CGFloat = 240
    var contentWidth: CGFloat = 240
}

@MainActor
private final class SidebarEdgeRecorder {
    var frame: CGRect = .zero
    var detailMinX: CGFloat = 0
}

/// The production layout with a sidebar column of one width, reporting where its content lands
/// in the window and where the detail begins.
private struct SidebarWidthHarness: View {
    let presentation: SidebarWidthPresentation
    let recorder: SidebarEdgeRecorder

    var body: some View {
        DashboardContentLayout(usesCompactQuickNotes: false, sidebarWidth: presentation.width) {
            Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { recorder.frame = $0 }
                .frame(width: presentation.contentWidth)
        } detail: {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: { recorder.detailMinX = $0 }
        }
    }
}

private struct DashboardDetailIdentityProbe: View {
    let lifecycle: DashboardDetailLifecycleRecorder

    var body: some View {
        Color.clear
            .onAppear { lifecycle.appearanceCount += 1 }
            .onDisappear { lifecycle.disappearanceCount += 1 }
    }
}


@MainActor
@Observable
private final class SettingsEditorLayoutState {
    var stacked = false
    @ObservationIgnored var editor: SettingsIdentityTextView?
    @ObservationIgnored var creationCount = 0
}

private struct SettingsEditorLayoutHarness: View {
    let state: SettingsEditorLayoutState
    var body: some View {
        SettingsRow(label: "Endpoint", description: "Provider URL") {
            SettingsIdentityEditor(state: state).frame(height: 28)
        }
        .environment(\.settingsStacksControls, state.stacked)
    }
}

private struct SettingsIdentityEditor: NSViewRepresentable {
    let state: SettingsEditorLayoutState
    func makeNSView(context: Context) -> SettingsIdentityTextView {
        let editor = SettingsIdentityTextView()
        state.editor = editor
        state.creationCount += 1
        return editor
    }
    func updateNSView(_ nsView: SettingsIdentityTextView, context: Context) {}
}

@MainActor
private final class SettingsIdentityTextView: NSTextView {
    private let testUndo = UndoManager()
    override var undoManager: UndoManager? { testUndo }
}
