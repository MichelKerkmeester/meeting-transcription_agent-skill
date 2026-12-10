// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Zoom State Global Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Darwin
import Foundation
import MuesliCore
import Observation
import SwiftTerm
import SwiftUI
import Testing
@testable import MuesliNativeApp

// These tests extend the process-wide zoom suite, so they share its opt-in gate and run one at a
// time in their own process. They host the real dashboard over a synthetic store in a temporary
// folder. Some pages scan folders under the home directory, so every dashboard test refuses to run
// unless CFFIXED_USER_HOME points at a synthetic home.

// MARK: - 1. FIXTURE
@MainActor
struct ZoomDashboardFixture {
    let controller: MuesliController
    let openMeetingID: Int64
    let support: URL

    /// Fixed dates in the past, so no row reads as upcoming and grouping is stable within a day.
    private static let base = Date(timeIntervalSince1970: 1_760_000_000)

    private static let notes = """
    ## Summary
    The team agreed to ship the Quillet beta on Friday and to collect feedback for two weeks.

    ## Decisions
    - Ship the beta to the design partners first.
    - Keep the old export path until the migration finishes.
    """

    private static let transcript = """
    [00:00:05] You: Thanks for joining, the goal today is to agree on the beta date.
    [00:00:14] Speaker 1: Friday works if the export path stays as it is.
    [00:00:31] You: Then we keep it until the migration finishes.
    """

    static func requireSyntheticHome() throws {
        // The account's home comes from the user database, not from the environment.
        let realHome = String(cString: getpwuid(getuid()).pointee.pw_dir)
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        try #require(
            home != realHome && !home.hasPrefix(realHome + "/"),
            "Set CFFIXED_USER_HOME to a synthetic folder; the home is still \(home)"
        )
    }

    /// A controller over a temporary store and config: enough meetings and dictionary words that
    /// both lists scroll, a folder, a few dictations and one person with a stored voice.
    static func make() throws -> ZoomDashboardFixture {
        try requireSyntheticHome()
        _ = NSApplication.shared
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-zoom-state-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: support.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: support)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: support, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )

        let folderID = try store.createFolder(name: "Synthetic projects")
        var meetingIDs: [Int64] = []
        for index in 0..<40 {
            let start = base.addingTimeInterval(Double(index) * -43_200 - 3_600)
            meetingIDs.append(try store.insertMeeting(
                title: "Synthetic meeting \(index + 1)",
                calendarEventID: nil,
                startTime: start,
                endTime: start.addingTimeInterval(Double(25 + index % 4 * 5) * 60),
                rawTranscript: transcript,
                formattedNotes: notes,
                micAudioPath: nil,
                systemAudioPath: nil,
                savedRecordingPath: nil,
                folderID: index % 5 == 4 ? folderID : nil
            ))
        }
        try seedPersonWithVoice(in: store, meetingID: meetingIDs[0])

        for index in 0..<6 {
            let start = base.addingTimeInterval(Double(index) * -5_400)
            _ = try store.insertDictation(
                text: "Synthetic dictation number \(index + 1) about the beta release note.",
                durationSeconds: Double(6 + index),
                targetAppName: "Notes",
                targetAppBundleID: "com.example.notes",
                startedAt: start,
                endedAt: start.addingTimeInterval(Double(6 + index))
            )
        }

        let words = (1...40).map { index in
            CustomWord(
                id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index))!,
                word: String(format: "synthterm%02d", index),
                replacement: index % 3 == 0 ? String(format: "Synthterm %02d", index) : nil,
                addedAt: base.addingTimeInterval(Double(index) * 10)
            )
        }
        controller.updateConfig {
            $0.customWords = words
            $0.dictionarySuggestions = []
            $0.agentTerminalFolder = support.path
            $0.agentTerminalSkillFolder = support.path
        }
        DictionaryBrowserState.shared.query = DictionaryQuery()
        return ZoomDashboardFixture(controller: controller, openMeetingID: meetingIDs[0], support: support)
    }

    private static func seedPersonWithVoice(in store: DictationStore, meetingID: Int64) throws {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:person-a",
                displayName: "Person A",
                emailAddress: nil
            )
        )
        let personID = try #require(try store.searchMeetingPeople(query: "Person A").first?.personID)
        _ = try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: [Float](repeating: 0.1, count: SpeakerVoiceprintModel.dimension),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12,
                sampleStart: 5,
                sampleEnd: 17
            )
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
    }

    /// Points the app state at one page and reloads the history from the synthetic store.
    func show(_ tab: DashboardTab, chatMode: ChatPageMode = .chat, opensMeeting: Bool = false) {
        let state = controller.appState
        state.searchQuery = ""
        state.selectedTab = tab
        state.chatPageMode = chatMode
        state.selectedSettingsPane = .general
        state.meetingDetailReturnDestination = .meetings
        if opensMeeting {
            state.selectedMeetingID = openMeetingID
            state.meetingsNavigationState = .document(openMeetingID)
        } else {
            state.selectedMeetingID = nil
            state.selectedMeetingRecord = nil
            state.meetingsNavigationState = .browser
        }
        controller.syncAppState()
    }

    func remove() {
        try? FileManager.default.removeItem(at: support)
    }
}

// MARK: - 2. HELPERS
/// SwiftUI's accessibility nodes answer these selectors without declaring the protocol, so the
/// nodes are kept as objects and asked through the selectors.
@MainActor
struct ZoomAccessibilityNode {
    let node: NSObject

    private func object(_ name: String) -> Any? {
        let selector = NSSelectorFromString(name)
        return node.responds(to: selector) ? node.perform(selector)?.takeUnretainedValue() : nil
    }

    var label: String? { object("accessibilityLabel") as? String }
    var role: String? { object("accessibilityRole") as? String }
    var children: [Any] { object("accessibilityChildren") as? [Any] ?? [] }

    func press() -> Bool {
        let selector = NSSelectorFromString("accessibilityPerformPress")
        guard node.responds(to: selector) else { return false }
        let method = unsafeBitCast(node.method(for: selector), to: (@convention(c) (AnyObject, Selector) -> Bool).self)
        return method(node, selector)
    }

    static func all(_ node: Any) -> [ZoomAccessibilityNode] {
        guard let node = node as? NSObject else { return [] }
        let element = ZoomAccessibilityNode(node: node)
        return [element] + element.children.flatMap { all($0) }
    }
}

/// Fires once on the first write to the recording state the dashboard shows.
final class ZoomRecordingWriteProbe: @unchecked Sendable {
    private(set) var wrote = false

    @MainActor
    init(_ appState: AppState) {
        withObservationTracking {
            _ = appState.isMeetingRecording
            _ = appState.isMeetingRecordingPaused
        } onChange: { [self] in
            wrote = true
        }
    }
}

/// One scroll view the test scrolled, with its distance from the top of the content.
@MainActor
struct ZoomScrollRecord {
    let view: NSScrollView
    let offset: CGFloat

    static func topOffset(_ view: NSScrollView) -> CGFloat {
        let visible = view.documentVisibleRect
        guard let document = view.documentView, !document.isFlipped else { return visible.minY }
        return document.bounds.height - visible.maxY
    }
}

// MARK: - 3. STATE PRESERVATION
@MainActor
extension MuesliZoomGlobalTests {
    static let stateSteps: [MuesliZoomStep] = [.percent150, .percent67, .percent100]

    func views(in root: NSView) -> [NSView] { [root] + root.subviews.flatMap { views(in: $0) } }

    func settleDashboard(_ view: NSView, rounds: Int = 25) async {
        for _ in 0..<rounds {
            view.layoutSubtreeIfNeeded()
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(25))
        }
    }

    /// A titled window like the main window, at the size the operator constraint names.
    func dashboardWindow(_ fixture: ZoomDashboardFixture) -> NSWindow {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: DashboardRootView(appState: fixture.controller.appState, controller: fixture.controller))
        // The test sets the window size itself; the hosting view must not resize it.
        host.sizingOptions = []
        let window = NSWindow(
            contentRect: NSRect(x: 120, y: 80, width: 1225, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        return window
    }

    /// The whole zoom path of a View menu command: the model step, then the window minimum.
    func applyZoomStep(_ step: MuesliZoomStep, to window: NSWindow) async {
        setGlobalZoom(step)
        window.applyZoomedContentMinimum(base: DashboardWindowLayout.baseContentSize, factor: step.factor)
        if let content = window.contentView { await settleDashboard(content) }
        if let sheet = window.attachedSheet?.contentView { await settleDashboard(sheet, rounds: 5) }
    }

    func typeText(_ text: String, into field: NSTextField, in window: NSWindow) throws {
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)
        editor.insertText(text, replacementRange: editor.selectedRange())
    }

    func textFields(in root: NSView, placeholder: String) -> [NSTextField] {
        views(in: root).compactMap { $0 as? NSTextField }.filter {
            ($0.placeholderString ?? $0.placeholderAttributedString?.string) == placeholder
        }
    }

    /// Scrolls every scroll view with enough content a little way down and records where it
    /// settled. The offset stays reachable at 67%, where the content is a third shorter.
    func scrollEveryLongList(in root: NSView, by offset: CGFloat = 60) async -> [ZoomScrollRecord] {
        let scrollViews = views(in: root).compactMap { $0 as? NSScrollView }.filter { view in
            guard let document = view.documentView else { return false }
            return document.bounds.height - view.contentView.bounds.height > 600
        }
        for view in scrollViews {
            guard let document = view.documentView else { continue }
            let y = document.isFlipped ? offset : document.bounds.height - view.contentView.bounds.height - offset
            view.contentView.scroll(to: NSPoint(x: view.contentView.bounds.origin.x, y: y))
            view.reflectScrolledClipView(view.contentView)
        }
        await settleDashboard(root, rounds: 10)
        return scrollViews.map { ZoomScrollRecord(view: $0, offset: ZoomScrollRecord.topOffset($0)) }
    }

    /// The scroll views keep their objects and their position: never reset to the top, and back at
    /// actual size exactly where they were.
    func expectScrollPositions(_ records: [ZoomScrollRecord], in root: NSView, at step: MuesliZoomStep) {
        let present = views(in: root)
        for record in records {
            let offset = ZoomScrollRecord.topOffset(record.view)
            print("ZOOM-STATE scroll \(type(of: record.view)) at \(step.rawValue)%: \(record.offset) -> \(offset)")
            #expect(present.contains { $0 === record.view }, "a scroll view was replaced at \(step.rawValue)%")
            #expect(offset > 0, "a scroll view went back to the top at \(step.rawValue)%")
            if step == .actualSize {
                #expect(abs(offset - record.offset) <= 0.5, "scroll offset \(record.offset) became \(offset)")
            }
        }
    }

    @Test("a zoom keeps the chat composer draft, selection and undo, an open search sheet, and the recording state")
    func zoomKeepsComposerAndSheet() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let fixture = try ZoomDashboardFixture.make()
        defer { fixture.remove() }
        let appState = fixture.controller.appState
        fixture.show(.meetingChat, chatMode: .chat)
        // The dashboard shows a recording in progress; the zoom path must never write that state.
        appState.isMeetingRecording = true
        defer { appState.isMeetingRecording = false }

        let window = dashboardWindow(fixture)
        defer { window.contentView = nil; window.close() }
        let root = try #require(window.contentView)
        await settleDashboard(root)

        let editorID = NSUserInterfaceItemIdentifier("meeting-chat-editor")
        let typed = "Which decisions did the Quillet review settle?"
        var composer = try #require(views(in: root).first { $0.identifier == editorID } as? NSTextView)
        #expect(window.makeFirstResponder(composer))
        composer.insertText(typed, replacementRange: composer.selectedRange())
        await settleDashboard(root)
        // Typing expands the composer, so read the editor again once that layout has settled.
        composer = try #require(views(in: root).first { $0.identifier == editorID } as? NSTextView)
        let selection = NSRange(location: 6, length: 9)
        composer.setSelectedRange(selection)
        await settleDashboard(root, rounds: 5)
        #expect(composer.string == typed)
        let canUndo = composer.undoManager?.canUndo == true
        #expect(canUndo)
        let mainResponder = window.firstResponder

        // SwiftUI presents a sheet only from a window on screen. Fully transparent, the window takes
        // no clicks and shows nothing; it is never made key, so the operator's focus stays put.
        window.alphaValue = 0
        window.orderFrontRegardless()
        defer {
            appState.globalSearchPresented = false
            window.orderOut(nil)
        }
        await settleDashboard(root, rounds: 5)
        appState.globalSearchPresented = true
        var sheet: NSWindow?
        for _ in 0..<40 {
            sheet = window.attachedSheet
            if let sheet {
                sheet.alphaValue = 0
                break
            }
            await settleDashboard(root, rounds: 2)
        }
        let searchSheet = try #require(sheet, "the global search sheet did not attach")
        let sheetRoot = try #require(searchSheet.contentView)
        await settleDashboard(sheetRoot, rounds: 10)
        let searchField = try #require(textFields(in: sheetRoot, placeholder: "Search all history…").first)
        try typeText("Quillet", into: searchField, in: searchSheet)
        await settleDashboard(sheetRoot, rounds: 10)
        #expect(searchField.stringValue == "Quillet")
        let sheetResponder = searchSheet.firstResponder

        let probe = ZoomRecordingWriteProbe(appState)
        for step in Self.stateSteps {
            await applyZoomStep(step, to: window)
            let present = views(in: root)
            #expect(present.contains { $0 === composer }, "the composer editor was replaced at \(step.rawValue)%")
            #expect(composer.string == typed)
            #expect(composer.selectedRange() == selection)
            #expect((composer.undoManager?.canUndo == true) == canUndo)
            #expect(abs((composer.font?.pointSize ?? 0) - 14 * step.factor) < 0.01, "the composer did not follow the zoom")
            #expect(window.firstResponder === mainResponder)

            #expect(window.attachedSheet === searchSheet, "the search sheet closed at \(step.rawValue)%")
            #expect(views(in: sheetRoot).contains { $0 === searchField }, "the search field was replaced at \(step.rawValue)%")
            #expect(searchField.stringValue == "Quillet")
            #expect(searchSheet.firstResponder === sheetResponder)

            #expect(!probe.wrote, "the zoom wrote the recording state at \(step.rawValue)%")
            #expect(appState.isMeetingRecording)
        }

        // The typed question was one undo action. If a zoom had registered its own, undoing once
        // would revert that instead and leave the draft in place.
        if let undoManager = composer.undoManager, undoManager.groupingLevel == 0 {
            window.makeFirstResponder(composer)
            undoManager.undo()
            await settleDashboard(root, rounds: 5)
            #expect(composer.string.isEmpty, "the top undo action was not the typed question")
        } else {
            print("ZOOM-STATE undo group still open; undo replay skipped")
        }
    }

    @Test("a zoom keeps the dictionary add row drafts, the dictionary search text and the list scroll position")
    func zoomKeepsDictionaryDrafts() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let fixture = try ZoomDashboardFixture.make()
        defer { fixture.remove() }
        fixture.show(.dictionary)
        let window = dashboardWindow(fixture)
        defer { window.contentView = nil; window.close() }
        let root = try #require(window.contentView)
        await settleDashboard(root)

        let search = try #require(textFields(in: root, placeholder: "Search words and replacements").first)
        try typeText("synth", into: search, in: window)
        await settleDashboard(root, rounds: 10)

        let wordFieldsBefore = textFields(in: root, placeholder: "Word")
        let replaceFieldsBefore = textFields(in: root, placeholder: "Replace with")
        // SwiftUI builds its accessibility tree for the hosted page only while this is on.
        let attribute = NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
        let previous = NSApp.accessibilityAttributeValue(attribute)
        NSApp.accessibilitySetValue(true, forAttribute: attribute)
        defer { NSApp.accessibilitySetValue(previous, forAttribute: attribute) }
        let addButton = try #require(ZoomAccessibilityNode.all(root).first {
            $0.role == NSAccessibility.Role.button.rawValue && $0.label?.contains("Add new") == true
        })
        #expect(addButton.press())
        await settleDashboard(root)

        let wordField = try #require(textFields(in: root, placeholder: "Word").first { field in
            !wordFieldsBefore.contains { $0 === field }
        }, "the add row did not open")
        let replaceField = try #require(textFields(in: root, placeholder: "Replace with").first { field in
            !replaceFieldsBefore.contains { $0 === field }
        })
        try typeText("Zorvanix", into: wordField, in: window)
        try typeText("Zorvanix Labs", into: replaceField, in: window)
        await settleDashboard(root, rounds: 10)
        let responder = window.firstResponder

        let scrolled = await scrollEveryLongList(in: root)
        try #require(!scrolled.isEmpty, "the dictionary list has no scroll view long enough to scroll")

        for step in Self.stateSteps {
            await applyZoomStep(step, to: window)
            let present = views(in: root)
            for field in [search, wordField, replaceField] {
                #expect(present.contains { $0 === field }, "a dictionary field was replaced at \(step.rawValue)%")
            }
            #expect(search.stringValue == "synth")
            #expect(wordField.stringValue == "Zorvanix")
            #expect(replaceField.stringValue == "Zorvanix Labs")
            #expect(window.firstResponder === responder)
            expectScrollPositions(scrolled, in: root, at: step)
        }
    }

    @Test("a zoom keeps the meetings list scroll position")
    func zoomKeepsMeetingsScroll() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let fixture = try ZoomDashboardFixture.make()
        defer { fixture.remove() }
        fixture.show(.meetings)
        let window = dashboardWindow(fixture)
        defer { window.contentView = nil; window.close() }
        let root = try #require(window.contentView)
        await settleDashboard(root)

        let scrolled = await scrollEveryLongList(in: root)
        try #require(!scrolled.isEmpty, "the meetings list has no scroll view long enough to scroll")
        for step in Self.stateSteps {
            await applyZoomStep(step, to: window)
            expectScrollPositions(scrolled, in: root, at: step)
        }
    }

    /// The parent of a process, so the test only ever signals the shell it started itself.
    private func parentPID(of pid: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }

    /// Hangs up the test's own shell, then kills it if it is still there. Never any other process.
    private func stopOwnShell(_ pid: pid_t) async {
        guard pid > 0, parentPID(of: pid) == getpid() else { return }
        kill(pid, SIGHUP)
        for _ in 0..<40 {
            guard kill(pid, 0) == 0, parentPID(of: pid) == getpid() else { break }
            try? await Task.sleep(for: .milliseconds(50))
        }
        if kill(pid, 0) == 0, parentPID(of: pid) == getpid() { kill(pid, SIGKILL) }
    }

    @Test("a zoom keeps the Agent terminal view, its shell and its output, and reflows the grid")
    func zoomKeepsAgentTerminal() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let fixture = try ZoomDashboardFixture.make()
        defer { fixture.remove() }
        let session = AgentTerminalSession.shared
        try #require(session.state != .running, "another shell already runs in the shared Agent terminal")

        fixture.show(.meetingChat, chatMode: .terminal)
        // A harmless shell: it prints a marker, then waits on its input until it is hung up.
        session.start(plan: AgentTerminalLaunchPlan(
            executable: "/bin/sh",
            arguments: ["-c", "printf READY; exec cat"],
            workingDirectory: fixture.support.path,
            environment: ["PATH": "/usr/bin:/bin"]
        ))
        let terminal = try #require(session.terminalView)
        let pid = terminal.process.shellPid
        try #require(pid > 0 && parentPID(of: pid) == getpid(), "the test did not start its own shell")
        // A failed requirement below must not leave the test's shell behind.
        defer {
            if kill(pid, 0) == 0, parentPID(of: pid) == getpid() { kill(pid, SIGKILL) }
        }
        let baseSize = terminal.font.pointSize

        let window = dashboardWindow(fixture)
        let root = try #require(window.contentView)
        await settleDashboard(root)

        func buffer() -> String {
            String(data: terminal.getBufferAsData(kind: .active, encoding: .utf8), encoding: .utf8) ?? ""
        }
        for _ in 0..<100 {
            if buffer().contains("READY") { break }
            try? await Task.sleep(for: .milliseconds(50))
        }

        #expect(buffer().contains("READY"))
        #expect(terminal.window === window, "the terminal is not on the page")
        let container = terminal.superview
        let actualColumns = terminal.terminalDimensions.cols
        print("ZOOM-STATE terminal pid \(pid), \(actualColumns) columns at 100%")

        for step in Self.stateSteps {
            await applyZoomStep(step, to: window)
            let columns = terminal.terminalDimensions.cols
            print("ZOOM-STATE terminal \(columns) columns at \(step.rawValue)%")
            #expect(session.terminalView === terminal, "the terminal view was replaced at \(step.rawValue)%")
            #expect(terminal.superview === container, "the terminal host was rebuilt at \(step.rawValue)%")
            #expect(terminal.process.shellPid == pid)
            #expect(kill(pid, 0) == 0, "the shell is gone at \(step.rawValue)%")
            #expect(session.state == .running)
            #expect(buffer().contains("READY"), "the output is gone at \(step.rawValue)%")
            #expect(abs(terminal.font.pointSize - baseSize * step.factor) < 0.01)
            switch step {
            case .percent150: #expect(columns < actualColumns)
            case .percent67: #expect(columns > actualColumns)
            default: #expect(columns == actualColumns)
            }
        }

        window.contentView = nil
        window.close()
        await stopOwnShell(pid)
        #expect(kill(pid, 0) != 0 || parentPID(of: pid) != getpid(), "the test shell is still running")
    }
}

// MARK: - 4. EXEMPT SURFACES AND LIVE EQUALS FRESH
@MainActor
extension MuesliZoomGlobalTests {
    func capture(_ view: NSView) -> NSBitmapImageRep? {
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    func pixels(_ bitmap: NSBitmapImageRep) -> Data? {
        guard let data = bitmap.bitmapData else { return nil }
        return Data(bytes: data, count: bitmap.bytesPerRow * bitmap.pixelsHigh)
    }

    /// A capture once four captures in a row, 200 ms apart, draw the same pixels, so a late layout
    /// pass or a load that lands after the first frame does not count.
    func stableCapture(_ view: NSView) async -> NSBitmapImageRep? {
        await settleDashboard(view, rounds: 15)
        var previous = capture(view)
        var repeats = 0
        for _ in 0..<60 {
            try? await Task.sleep(for: .milliseconds(200))
            let next = capture(view)
            if let next, let previous, pixels(next) == pixels(previous) {
                repeats += 1
                if repeats >= 4 { return next }
            } else {
                repeats = 0
            }
            previous = next
        }
        return nil
    }

    /// Compares two captures and keeps both as PNG files when they differ.
    @discardableResult
    func expectSamePixels(_ first: NSBitmapImageRep?, _ second: NSBitmapImageRep?, _ name: String) -> Bool {
        guard let first, let second else {
            Issue.record("\(name): no stable capture")
            return false
        }
        if first.pixelsWide == second.pixelsWide, first.pixelsHigh == second.pixelsHigh, pixels(first) == pixels(second) {
            return true
        }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-zoom-diff-\(name)-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? first.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("first.png"))
        try? second.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("second.png"))
        Issue.record("\(name): the pictures differ. Pictures: \(folder.path)")
        return false
    }

    /// The same live view at 100% and at 200% draws the same pixels.
    func expectIgnoresZoom(_ view: NSView, _ name: String) async {
        setGlobalZoom(.actualSize)
        let actual = await stableCapture(view)
        setGlobalZoom(.percent200)
        let zoomed = await stableCapture(view)
        setGlobalZoom(.actualSize)
        if expectSamePixels(actual, zoomed, name) { print("ZOOM-STATE exempt \(name): same pixels at 100% and 200%") }
    }

    @Test("exempt surfaces draw the same pixels at 100% and 200%, and a zoomed control row does not")
    func exemptSurfacesIgnoreZoom() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }

        let pill = FeedbackCapturePillView(state: .readyToCopy(partial: "frames failed"), copy: {}, reduceMotionOverride: true)
        let (pillWindow, pillHost) = host(pill)
        defer { pillWindow.contentView = nil }
        await expectIgnoresZoom(pillHost, "feedback-capture-pill")
        // A fresh pill built at 200% also matches, so no untracked read hides a zoom.
        let pillActual = await stableCapture(pillHost)
        setGlobalZoom(.percent200)
        let (freshPillWindow, freshPill) = host(FeedbackCapturePillView(state: .readyToCopy(partial: "frames failed"), copy: {}, reduceMotionOverride: true))
        defer { freshPillWindow.contentView = nil }
        let pillFresh = await stableCapture(freshPill)
        expectSamePixels(pillActual, pillFresh, "feedback-capture-pill-fresh")
        setGlobalZoom(.actualSize)

        let instruction = NotchLiveInstructionView(
            instruction: "Open the synthetic report", status: "Reading the page", appName: "Notes",
            appIcon: nil, accent: .blue, requiresReview: true, onCollapse: {}, onCancel: {}
        )
        let (instructionWindow, instructionHost) = host(instruction)
        defer { instructionWindow.contentView = nil }
        await expectIgnoresZoom(instructionHost, "notch-instruction")

        let transcript = FloatingMeetingTranscriptPanelController(
            onHoverChanged: { _ in }, onOpenNotes: {}, onDismiss: {}, onTogglePause: {}
        )
        transcript.update(
            transcript: "You: Thanks for joining, the goal today is the beta date.\nSpeaker 1: Friday works.",
            partialYou: "", partialOthers: ""
        )
        let container = NSView(frame: NSRect(origin: .zero, size: FloatingMeetingTranscriptPlacement.panelSize))
        let transcriptWindow = NSWindow(contentRect: container.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        transcriptWindow.appearance = NSAppearance(named: .darkAqua)
        transcriptWindow.contentView = container
        transcript.show(in: container, frame: container.bounds)
        defer { transcript.close(); transcriptWindow.contentView = nil }
        await expectIgnoresZoom(container, "floating-transcript")

        let guide = CotypistSetupGuideController()
        guide.show(inputSourceName: "Synthetic Input", suggestsRelogin: true)
        defer { guide.dismiss() }
        if let guideHost = NSApp.windows.compactMap(\.contentView).last(where: {
            String(describing: type(of: $0)).contains("CotypistSetupGuideView")
        }) {
            await expectIgnoresZoom(guideHost, "cotypist-guide")
        } else {
            Issue.record("the Cotypist setup guide panel was not found")
        }

        if let screen = NSScreen.main {
            let notch = NotchIndicatorController(resolveGeometry: { screen in
                .init(cutout: CGRect(x: screen.frame.midX - 90, y: screen.frame.maxY - 32, width: 180, height: 32), wingWidth: 110)
            })
            defer { notch.hide() }
            #expect(notch.showStatus(on: screen, kind: .warning, message: "Synthetic status line"))
            if let statusHost = NSApp.windows.compactMap(\.contentView).last(where: {
                String(describing: type(of: $0)).contains("NotchStatusView")
            }) {
                await expectIgnoresZoom(statusHost, "notch-status")
            } else {
                Issue.record("the notch status panel was not found")
            }
        }

        // Control: a main window row reads the zoom, so at 200% it is about twice as tall and differs.
        let row = SettingsRow(label: "Synthetic setting", description: "A row that follows the main window zoom.") {
            Text("On")
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        let (rowWindow, rowHost) = host(row)
        defer { rowWindow.contentView = nil }
        let rowActual = await stableCapture(rowHost)
        let actualHeight = rowHost.fittingSize.height
        setGlobalZoom(.percent200)
        let rowZoomed = await stableCapture(rowHost)
        let zoomedHeight = rowHost.fittingSize.height
        setGlobalZoom(.actualSize)
        print("ZOOM-STATE control row height \(actualHeight) -> \(zoomedHeight)")
        #expect(zoomedHeight >= actualHeight * 1.8)
        let rowPixelsDiffer = rowActual.flatMap { pixels($0) } != rowZoomed.flatMap { pixels($0) }
        #expect(rowPixelsDiffer)
    }

    /// A borderless window at the main window's default size, with the frame fixed so the hosting
    /// view never resizes it.
    func pageWindow(_ fixture: ZoomDashboardFixture) -> (NSWindow, NSView) {
        _ = NSApplication.shared
        let size = NSSize(width: 1225, height: 800)
        let host = NSHostingView(rootView: DashboardRootView(appState: fixture.controller.appState, controller: fixture.controller)
            .frame(width: size.width, height: size.height, alignment: .topLeading))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        return (window, host)
    }

    @Test("a page zoomed live from 100% to 150% draws the same pixels as the page built at 150%")
    func liveZoomedPagesEqualFreshPages() async throws {
        setGlobalZoom(.actualSize)
        defer { setGlobalZoom(.actualSize) }
        let fixture = try ZoomDashboardFixture.make()
        defer { fixture.remove() }

        let pages: [(name: String, tab: DashboardTab, opensMeeting: Bool)] = [
            ("meetings", .meetings, false),
            ("meeting-detail", .meetings, true),
            ("dictionary", .dictionary, false),
            ("people", .people, false),
            ("chat", .meetingChat, false),
            ("settings", .settings, false),
            ("dictations", .dictations, false),
            ("insights", .insights, false),
            ("models", .models, false),
            ("shortcuts", .shortcuts, false),
            ("about", .about, false),
        ]
        for page in pages {
            setGlobalZoom(.actualSize)
            fixture.show(page.tab, opensMeeting: page.opensMeeting)
            let (liveWindow, live) = pageWindow(fixture)
            await settleDashboard(live)
            setGlobalZoom(.percent150)
            let livePicture = await stableCapture(live)

            let (freshWindow, fresh) = pageWindow(fixture)
            let freshPicture = await stableCapture(fresh)
            if expectSamePixels(livePicture, freshPicture, "live-fresh-\(page.name)") {
                print("ZOOM-STATE live equals fresh at 150%: \(page.name)")
            }
            liveWindow.contentView = nil
            freshWindow.contentView = nil
        }
    }
}
