// ───────────────────────────────────────────────────────────────
// MODULE: Screenshot Reference Render Tests
// ───────────────────────────────────────────────────────────────
// Draws the screenshot reference: every page, panel and shared component of the app from
// invented fixture data, in Dark, one PNG per state. It is never part of
// the normal gate: the suite is disabled unless MUESLI_SCREENSHOT_RENDER=1.
//
// Environment:
//   MUESLI_SCREENSHOT_RENDER=1  enables the suite
//   MUESLI_SCREENSHOT_ROOT      REQUIRED: the output folder. Screens go to screens/<theme>/ and
//                               components to components/<theme>/, with manifest.tsv beside them.
//   MUESLI_SCREENSHOT_THEMES    comma separated themes; dark is the only one (default dark)
//   MUESLI_SCREENSHOT_ONLY      optional comma separated shot names, to redraw a few
//   CFFIXED_USER_HOME           REQUIRED: a synthetic home folder. Several pages scan folders
//                               under the home directory, so without it a page would read the
//                               operator's real library. The suite refuses the real home.
import AppKit
import AVFoundation
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

// MARK: - 1. SUITE
private let screenshotRenderEnabled = ProcessInfo.processInfo.environment["MUESLI_SCREENSHOT_RENDER"] == "1"

@MainActor
@Suite("Screenshot reference renders", .serialized, .enabled(if: screenshotRenderEnabled, "Set MUESLI_SCREENSHOT_RENDER=1 to draw the reference"))
struct ScreenshotReferenceRenderTests {
    enum Theme: String, CaseIterable {
        case dark
    }

    /// One picture: a name, what state it shows, how big it is and how to build it.
    struct Shot {
        let name: String
        let state: String
        /// nil draws the view at its own fitting size, at `fitWidth` wide.
        var size: NSSize?
        var fitWidth: CGFloat = 560
        var prepare: (Fixture) -> Void = { _ in }
        let view: (Fixture) -> AnyView
    }

    private var environment: [String: String] { ProcessInfo.processInfo.environment }

    private var themes: [Theme] {
        (environment["MUESLI_SCREENSHOT_THEMES"] ?? "dark")
            .split(separator: ",")
            .compactMap { Theme(rawValue: $0.trimmingCharacters(in: .whitespaces)) }
    }

    private var only: Set<String>? {
        guard let raw = environment["MUESLI_SCREENSHOT_ONLY"], !raw.isEmpty else { return nil }
        return Set(raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
    }

    @Test("draw every screen and every component in every theme")
    func renderReference() async throws {
        let rootPath = try #require(environment["MUESLI_SCREENSHOT_ROOT"], "Set MUESLI_SCREENSHOT_ROOT to the output folder")
        let root = URL(fileURLWithPath: rootPath, isDirectory: true)
        // The account's home comes from the user database, not the environment, so this holds
        // even when HOME is overridden.
        let realHome = String(cString: getpwuid(getuid()).pointee.pw_dir)
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        try #require(
            home != realHome && !home.hasPrefix(realHome + "/"),
            "Set CFFIXED_USER_HOME to a synthetic folder; the home is still \(home)"
        )
        let themes = themes
        try #require(!themes.isEmpty, "MUESLI_SCREENSHOT_THEMES names no theme")
        let fixture = try Fixture.make()
        let empty = try Fixture.make(empty: true)
        defer {
            MuesliTheme.zoom.set(MuesliZoomStep(rawValue: 100)!)
        }
        MuesliTheme.zoom.set(MuesliZoomStep(rawValue: 100)!)

        var manifest: [String] = ["kind\tname\ttheme\tfile\twidth\theight\tstable\tstate"]
        let groups: [(kind: String, shots: [Shot])] = [
            ("screens", ScreenCatalog.shots(empty: empty)),
            ("components", ComponentCatalog.shots()),
        ]
        for group in groups {
            for theme in themes {
                let folder = root.appendingPathComponent(group.kind, isDirectory: true)
                    .appendingPathComponent(theme.rawValue, isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                for shot in group.shots where only?.contains(shot.name) ?? true {
                    let target = shot.name.hasSuffix("-empty") || shot.name.contains("-empty-") ? empty : fixture
                    fixture.reset()
                    empty.reset()
                    shot.prepare(target)
                    let result = await Capture.stable(shot.view(target), size: shot.size, fitWidth: shot.fitWidth)
                    guard let picture = result.picture else {
                        Issue.record("\(shot.name) drew nothing in \(theme.rawValue)")
                        continue
                    }
                    let url = folder.appendingPathComponent("\(shot.name).png")
                    try #require(picture.representation(using: .png, properties: [:])).write(to: url)
                    manifest.append([
                        group.kind, shot.name, theme.rawValue,
                        "\(group.kind)/\(theme.rawValue)/\(shot.name).png",
                        "\(picture.pixelsWide)", "\(picture.pixelsHigh)",
                        result.stable ? "stable" : "moving", shot.state,
                    ].joined(separator: "\t"))
                }
            }
        }
        let manifestURL = root.appendingPathComponent("manifest.tsv")
        try (manifest.joined(separator: "\n") + "\n").write(to: manifestURL, atomically: true, encoding: .utf8)
        print("SCREENSHOT-RENDER wrote \(manifest.count - 1) pictures to \(root.path)")
    }
}

// MARK: - 2. FIXTURE
/// A controller over a temporary store and config, seeded with invented meetings, a folder,
/// dictations, people with stored voices and dictionary words. Nothing here reads or writes the
/// operator's library.
@MainActor
final class Fixture {
    let controller: MuesliController
    let store: DictationStore
    let support: URL
    var openMeetingID: Int64 = 0
    var transcriptMeetingID: Int64 = 0
    var recordingMeetingID: Int64 = 0
    var playerMeetingID: Int64 = 0
    var processingMeetingID: Int64 = 0
    var recordingPath: String = ""
    /// The moment the Meetings list treats as now, so the invented meetings fall on the drawn day.
    var todayNow: Date?
    var openPanel: MeetingsListOpenPanel = .none
    /// Set while the open meeting sits in the folder for the folder shot, so reset files it back.
    var movedOpenMeeting = false

    var appState: AppState { controller.appState }

    /// Fixed dates in the past, so no row reads as upcoming and grouping is stable within a day.
    static let base = Date(timeIntervalSince1970: 1_760_000_000)

    static let meetingTitles = [
        "Zorvane quarterly planning", "Quillet design review", "Brennix Labs onboarding",
        "Telodo roadmap sync", "Fen-Karu launch retro", "Silparth hiring loop",
    ]

    static let people = ["Avery Quinn", "Jordan Vale", "Sam Ortega"]

    static let dictationTexts = [
        "Send the Quillet review notes to the design channel before the afternoon sync.",
        "Remind the Telodo team that the roadmap draft is ready for comments.",
        "Book a room for the Fen-Karu retro and add the launch metrics to the agenda.",
        "Draft a short reply to Brennix Labs about the onboarding timeline.",
        "Move the Silparth interview to Thursday and share the scorecard.",
        "Write down the three open questions from the Zorvane planning call.",
        "Check whether the vendor contract renews at the end of the quarter.",
        "Summarize the dictionary import results for the weekly update.",
    ]

    static func fixedID(_ index: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index))!
    }

    static let dictionaryWords: [CustomWord] = [
        CustomWord(id: fixedID(1), word: "Zorvane", replacement: nil, addedAt: base, tags: ["Clients"]),
        CustomWord(id: fixedID(2), word: "quillet", replacement: "Quillet", matchingThreshold: 0.92, addedAt: base.addingTimeInterval(10), tags: ["Product", "Clients"]),
        CustomWord(id: fixedID(3), word: "brenix labs", replacement: "Brennix Labs", addedAt: base.addingTimeInterval(20)),
        CustomWord(id: fixedID(4), word: "Telodo", replacement: nil, matchingThreshold: 0.78, addedAt: base.addingTimeInterval(30), tags: ["Team"]),
        CustomWord(id: fixedID(5), word: "fenkaru", replacement: "Fen-Karu", addedAt: base.addingTimeInterval(40), tags: ["Product", "Team", "Clients"]),
        CustomWord(id: fixedID(6), word: "Silparth", replacement: nil, addedAt: base.addingTimeInterval(50)),
    ]

    static let notes = """
    ## Summary
    The team agreed to ship the Quillet beta on Friday and to collect feedback for two weeks.

    ## Decisions
    - Ship the beta to the design partners first.
    - Keep the old export path until the migration finishes.

    ## Action items
    - [ ] Avery drafts the release note.
    - [x] Jordan checks the dictionary import on a clean install.
    """

    static let transcript = """
    [00:00:05] You: Thanks for joining, the goal today is to agree on the beta date.
    [00:00:14] Speaker 1: Friday works if the export path stays as it is.
    [00:00:31] You: Then we keep it until the migration finishes.
    [00:00:48] Speaker 1: I will draft the release note and send it around.
    [00:01:02] You: Great, and someone checks the dictionary import on a clean install.
    [00:01:15] Speaker 2: I can take that one, I still have a clean machine from last week.
    [00:01:29] You: Perfect. Anything else before we close?
    [00:01:36] Speaker 1: Only that the partner list needs a final check.
    """

    static let liveTranscript = """
    [00:00:04] You: Let us start with the launch checklist.
    [00:00:11] Others: The store page copy is final, the screenshots are still in review.
    [00:00:23] You: Then the screenshots are the one open item.
    """

    private init(controller: MuesliController, store: DictationStore, support: URL) {
        self.controller = controller
        self.store = store
        self.support = support
    }

    static func make(empty: Bool = false) throws -> Fixture {
        _ = NSApplication.shared
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-screenshot-render-\(UUID().uuidString)", isDirectory: true)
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
        let fixture = Fixture(controller: controller, store: store, support: support)
        if !empty { try fixture.seed() }
        controller.updateConfig {
            $0.customWords = empty ? [] : Self.dictionaryWords
            $0.dictionarySuggestions = []
            $0.agentTerminalFolder = "/private/tmp/synthetic-agent-folder"
            $0.agentTerminalSkillFolder = "/private/tmp/synthetic-skill-folder"
        }
        DictionaryBrowserState.shared.query = DictionaryQuery()
        return fixture
    }

    private func seed() throws {
        let folderID = try store.createFolder(name: "Client projects")
        var ids: [Int64] = []
        for (index, title) in Self.meetingTitles.enumerated() {
            let start = Self.base.addingTimeInterval(Double(index) * -86_400 - 3_600)
            let id = try store.insertMeeting(
                title: title,
                calendarEventID: nil,
                startTime: start,
                endTime: start.addingTimeInterval(Double(25 + index * 5) * 60),
                rawTranscript: Self.transcript,
                // The fourth meeting has no notes, so it opens on its transcript.
                formattedNotes: index == 3 ? "" : Self.notes,
                micAudioPath: nil,
                systemAudioPath: nil,
                savedRecordingPath: nil,
                folderID: index % 3 == 2 ? folderID : nil
            )
            ids.append(id)
        }
        openMeetingID = ids[0]
        transcriptMeetingID = ids[3]

        recordingPath = try Self.writeSyntheticRecording(in: support)
        let playerStart = Self.base.addingTimeInterval(-7 * 86_400)
        playerMeetingID = try store.insertMeeting(
            title: "Orvel partner check-in",
            calendarEventID: nil,
            startTime: playerStart,
            endTime: playerStart.addingTimeInterval(1_800),
            rawTranscript: Self.transcript,
            formattedNotes: Self.notes,
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingPath
        )

        let recordingStart = Self.base.addingTimeInterval(600)
        recordingMeetingID = try store.insertMeeting(
            title: "Halvik launch standup",
            calendarEventID: nil,
            startTime: recordingStart,
            endTime: recordingStart,
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.updateMeetingStatus(id: recordingMeetingID, status: .recording)
        try store.updateMeetingManualNotes(id: recordingMeetingID, manualNotes: "Launch checklist\n- Store page copy\n- Screenshots")

        let processingStart = Self.base.addingTimeInterval(-2 * 3_600)
        processingMeetingID = try store.insertMeeting(
            title: "Vantor budget review",
            calendarEventID: nil,
            startTime: processingStart,
            endTime: processingStart.addingTimeInterval(1_500),
            rawTranscript: Self.transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.updateMeetingStatus(id: processingMeetingID, status: .processing)

        try seedPeople(meetingID: openMeetingID)

        for (index, text) in Self.dictationTexts.enumerated() {
            let start = Self.base.addingTimeInterval(Double(index) * -5_400)
            _ = try store.insertDictation(
                text: text,
                durationSeconds: Double(6 + index),
                targetAppName: ["Notes", "Mail", "Slack"][index % 3],
                targetAppBundleID: ["com.example.notes", "com.example.mail", "com.example.chat"][index % 3],
                startedAt: start,
                endedAt: start.addingTimeInterval(Double(6 + index))
            )
        }
    }

    /// Invented people attached to the open meeting, each with one confirmed synthetic voice.
    private func seedPeople(meetingID: Int64) throws {
        for (index, name) in Self.people.enumerated() {
            try store.attachMeetingParticipant(
                meetingID: meetingID,
                participant: MeetingParticipantDraft(
                    participantIdentifier: "contact:fixture-\(index)",
                    displayName: name,
                    emailAddress: nil
                )
            )
            let personID = try #require(try store.searchMeetingPeople(query: name).first?.personID)
            let label = "Speaker \(index + 1)"
            _ = try store.insertSpeakerVoiceprints([
                SpeakerVoiceprint(
                    meetingID: meetingID,
                    route: .system,
                    speakerLabel: label,
                    speakerKey: "system:\(index + 1)",
                    embedding: [Float](repeating: 0.1 + Float(index) * 0.05, count: SpeakerVoiceprintModel.dimension),
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 12 + Double(index) * 4,
                    sampleStart: 5,
                    sampleEnd: 17
                )
            ])
            if index < 2 {
                try store.confirmSpeaker(meetingID: meetingID, route: .system, label: label, personID: personID)
            }
        }
    }

    /// Thirty seconds of a swelling and fading tone, so the player has a waveform to draw.
    static func writeSyntheticRecording(in folder: URL) throws -> String {
        let url = folder.appendingPathComponent("synthetic-recording.wav")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let frames = AVAudioFrameCount(16_000 * 30)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let samples = try #require(buffer.floatChannelData?[0])
        for index in 0..<Int(frames) {
            let time = Double(index) / 16_000
            let envelope = 0.15 + 0.6 * abs(sin(time * 0.9)) * (0.5 + 0.5 * sin(time * 3.1))
            samples[index] = Float(envelope * sin(2 * .pi * 220 * time))
        }
        try file.write(from: buffer)
        return url.path
    }

    /// Back to a calm dashboard between shots, so no state leaks from one picture to the next.
    func reset() {
        let state = appState
        state.searchQuery = ""
        state.globalSearchPresented = false
        state.selectedTab = .meetings
        state.chatPageMode = .chat
        state.selectedSettingsPane = .general
        state.selectedModelsCategory = .dictation
        state.meetingDetailReturnDestination = .meetings
        if movedOpenMeeting {
            controller.moveMeeting(id: openMeetingID, toFolder: nil)
            movedOpenMeeting = false
        }
        state.selectedFolderID = nil
        state.selectedMeetingID = nil
        state.selectedMeetingRecord = nil
        state.meetingsNavigationState = .browser
        state.meetingChatDocumentTarget = nil
        state.meetingSearchTarget = nil
        state.pendingFeatureTourInvitation = nil
        state.activeFeatureTour = nil
        controller.syncAppState()
        state.upcomingCalendarEvents = []
        state.isMeetingRecording = false
        state.isMeetingRecordingPaused = false
        state.liveMeetingTranscript = ""
        state.liveMeetingTranscriptOwnerID = nil
        state.liveMeetingPartialYou = ""
        state.liveMeetingPartialOthers = ""
        todayNow = nil
        openPanel = .none
    }

    /// Opens one tab of the main window.
    func show(_ tab: DashboardTab) {
        appState.selectedTab = tab
        controller.syncAppState()
    }

    /// Opens one meeting's page.
    func open(meeting id: Int64) {
        appState.selectedTab = .meetings
        appState.selectedMeetingID = id
        appState.meetingsNavigationState = .document(id)
        controller.syncAppState()
    }

    /// The dashboard as the main window draws it.
    var dashboard: AnyView {
        AnyView(
            DashboardRootView(appState: appState, controller: controller)
                .environment(\.meetingsTodayNow, todayNow)
                .environment(\.meetingsListOpenPanel, openPanel)
        )
    }

    /// The fixture day as the Meetings list sees it: half an hour after the base moment, with
    /// the morning's two meetings done and the launch standup recording.
    func showToday() {
        todayNow = Self.base.addingTimeInterval(1_800)
        show(.meetings)
    }

    /// Calendar events later on the drawn day, counted from the fixture's now.
    func seedTodayEvents() {
        let now = todayNow ?? Self.base
        let titles = ["Quillet weekly sync", "Brennix Labs intro call", "Telodo planning review"]
        appState.upcomingCalendarEvents = titles.enumerated().map { index, title in
            let start = now.addingTimeInterval(Double(index) * 4_500 + 2_700)
            return UnifiedCalendarEvent(
                id: "fixture-today-\(index)",
                title: title,
                startDate: start,
                endDate: start.addingTimeInterval(1_800),
                isAllDay: false,
                source: .eventKit,
                meetingURL: URL(string: "https://meet.example.com/abc-defg-\(index)")
            )
        }
    }

    /// A day with nothing on it, three days after the fixture meetings, and one event the next morning.
    func showQuietDay() {
        let now = Self.base.addingTimeInterval(3 * 86_400)
        todayNow = now
        show(.meetings)
        let tomorrow = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 9.5 * 3_600)
        appState.upcomingCalendarEvents = [
            UnifiedCalendarEvent(
                id: "fixture-tomorrow",
                title: "Quillet weekly sync",
                startDate: tomorrow,
                endDate: tomorrow.addingTimeInterval(1_800),
                isAllDay: false,
                source: .eventKit,
                meetingURL: URL(string: "https://meet.example.com/abc-defg-hij")
            ),
        ]
    }

    /// The Meetings list scoped to the fixture folder, which holds one of today's meetings.
    func showFolder() {
        guard let folderID = appState.folders.first?.id else { return }
        controller.moveMeeting(id: openMeetingID, toFolder: folderID)
        movedOpenMeeting = true
        controller.showMeetingsHome(folderID: folderID)
    }

    /// A meeting in progress, with a live transcript from both sides of the call.
    func startRecording() {
        open(meeting: recordingMeetingID)
        appState.isMeetingRecording = true
        appState.liveMeetingTranscriptOwnerID = recordingMeetingID
        appState.liveMeetingTranscript = Self.liveTranscript
        appState.liveMeetingPartialOthers = "And the release note goes out"
    }

    func meeting(_ id: Int64) -> MeetingRecord? {
        appState.meetingRows.first { $0.id == id } ?? (try? store.meeting(id: id))
    }
}

// MARK: - 3. CAPTURE
@MainActor
enum Capture {
    /// Draws until two whole renders in a row give the same picture, at most five renders. A view
    /// that keeps moving, such as a live waveform, returns its last render marked as moving.
    static func stable(
        _ content: AnyView,
        size: NSSize?,
        fitWidth: CGFloat
    ) async -> (picture: NSBitmapImageRep?, stable: Bool) {
        var last: NSBitmapImageRep?
        for _ in 0..<5 {
            guard let next = await render(content, size: size, fitWidth: fitWidth) else { continue }
            if let last, pixels(last) == pixels(next) { return (next, true) }
            last = next
        }
        return (last, false)
    }

    /// Hosts the view in a borderless window with the dark appearance and returns a capture
    /// once four captures in a row draw the same pixels, or the last one after about four seconds.
    private static func render(
        _ content: AnyView,
        size: NSSize?,
        fitWidth: CGFloat
    ) async -> NSBitmapImageRep? {
        _ = NSApplication.shared
        let appearance = NSAppearance(named: .darkAqua)
        let frameSize: NSSize
        if let size {
            frameSize = size
        } else if fitWidth == 0 {
            // A sheet or panel sets its own width, so measure it at its ideal size.
            let probe = NSHostingView(rootView: content.fixedSize())
            probe.appearance = appearance
            let fitting = probe.fittingSize
            frameSize = NSSize(width: max(1, ceil(fitting.width)), height: max(1, ceil(fitting.height)))
        } else {
            // Measure the view at the gallery width first, then host it at that size.
            let probe = NSHostingView(rootView: content.frame(width: fitWidth).fixedSize(horizontal: false, vertical: true))
            probe.appearance = appearance
            let fitting = probe.fittingSize
            frameSize = NSSize(width: fitWidth, height: max(1, ceil(fitting.height)))
        }
        // A fixed frame keeps the hosting view from resizing the window to the view's own size.
        let host = NSHostingView(rootView: content.frame(width: frameSize.width, height: frameSize.height, alignment: .topLeading))
        host.frame = NSRect(origin: .zero, size: frameSize)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = appearance
        window.contentView = host
        defer { window.contentView = nil }
        for _ in 0..<15 {
            host.layoutSubtreeIfNeeded()
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(20))
        }
        var previous = capture(host)
        var repeats = 0
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(200))
            let next = capture(host)
            if let next, let previous, pixels(next) == pixels(previous) {
                repeats += 1
                if repeats >= 4 { return next }
            } else {
                repeats = 0
            }
            previous = next
        }
        return previous
    }

    private static func capture(_ host: NSView) -> NSBitmapImageRep? {
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    /// The raw pixel bytes, so two captures compare without PNG encoding.
    private static func pixels(_ bitmap: NSBitmapImageRep) -> Data? {
        guard let data = bitmap.bitmapData else { return nil }
        return Data(bytes: data, count: bitmap.bytesPerRow * bitmap.pixelsHigh)
    }
}

// MARK: - 4. SCREENS
@MainActor
enum ScreenCatalog {
    static let window = NSSize(width: 1225, height: 800)
    static let narrow = NSSize(width: 860, height: 760)

    private static func page(_ name: String, _ state: String, size: NSSize = window, prepare: @escaping (Fixture) -> Void) -> ScreenshotReferenceRenderTests.Shot {
        .init(name: name, state: state, size: size, prepare: prepare, view: { $0.dashboard })
    }

    private static func sheet(_ name: String, _ state: String, width: CGFloat, size: NSSize? = nil, prepare: @escaping (Fixture) -> Void = { _ in }, _ view: @escaping (Fixture) -> AnyView) -> ScreenshotReferenceRenderTests.Shot {
        .init(name: name, state: state, size: size, fitWidth: width, prepare: prepare, view: { fixture in
            AnyView(view(fixture).background(MuesliTheme.backgroundBase))
        })
    }

    /// The full height of a long page at the main window width, so the whole page is one picture.
    /// The chat composer stays pinned to the bottom edge, as in the window.
    static let fullHeights: [String: CGFloat] = [
        "settings-general": 1320, "settings-dictation": 1180, "settings-meetings": 2550,
        "settings-appearance": 1000, "settings-experimental": 1090,
        "models-dictation": 1900, "models-postprocessing": 1240, "insights": 1790,
        "shortcuts": 1140, "about": 1430, "people": 1130,
    ]

    private static func full(_ key: String) -> NSSize? {
        fullHeights[key].map { NSSize(width: window.width, height: $0) }
    }

    static func shots(empty: Fixture) -> [ScreenshotReferenceRenderTests.Shot] {
        var shots: [ScreenshotReferenceRenderTests.Shot] = [
            page("01-meetings-list", "Meetings list: search on top, the Today band, one-line rows, the detail pane and the action bar") { $0.showToday() },
            page("01b-meetings-action-panel", "Meetings list with the action panel open for the selected meeting") { fixture in
                fixture.showToday()
                fixture.openPanel = .actions
            },
            page("01c-meetings-chat-panel", "Meetings list with the chat composer opened over the action bar by Command-J") { fixture in
                fixture.showToday()
                fixture.openPanel = .chat
            },
            page("01d-meetings-narrow", "Meetings list in a narrow window, the detail pane hidden", size: narrow) { $0.showToday() },
            page("02-meetings-today", "Today band with two recorded meetings, the live recording and three events coming up") { fixture in
                fixture.showToday()
                fixture.seedTodayEvents()
                fixture.appState.isMeetingRecording = true
            },
            page("02b-meetings-today-quiet-day", "Today band on a day with nothing yet, naming the next event") { $0.showQuietDay() },
            page("02c-meetings-today-folder", "A folder with a meeting today shows its own Today band, without calendar events") { fixture in
                fixture.showToday()
                fixture.seedTodayEvents()
                fixture.showFolder()
            },
            page("03-meetings-empty", "Meetings list with no meetings") { $0.show(.meetings) },
            page("04-meeting-notes", "A finished meeting open on its notes: the slim header, the document and the action bar") { $0.open(meeting: $0.openMeetingID) },
            page("04b-meeting-action-panel", "A finished meeting with the action panel open on every former header action") { fixture in
                fixture.open(meeting: fixture.openMeetingID)
                fixture.openPanel = .actions
            },
            page("04c-meeting-chat-panel", "A finished meeting with the composer floating over the action bar by Command-J") { fixture in
                fixture.open(meeting: fixture.openMeetingID)
                fixture.openPanel = .chat
            },
            page("05-meeting-transcript", "A finished meeting with no notes, open on its transcript") { $0.open(meeting: $0.transcriptMeetingID) },
            page("06-meeting-player", "A finished meeting with a saved recording and its player") { $0.open(meeting: $0.playerMeetingID) },
            page("07-meeting-recording-side-by-side", "A meeting recording live, notes and live transcript side by side") { $0.startRecording() },
            page("08-meeting-recording-narrow", "A meeting recording live in a narrow window, one pane with the Notes and Live switch", size: narrow) { $0.startRecording() },
            page("09-meeting-recording-paused", "A meeting recording, paused") { fixture in
                fixture.startRecording()
                fixture.appState.isMeetingRecordingPaused = true
            },
            page("10-meeting-processing", "A meeting that stopped recording and is being processed") { $0.open(meeting: $0.processingMeetingID) },
            page("11-search-results", "Search typed in the main window, the meetings and dictations that match") { fixture in
                fixture.show(.meetings)
                fixture.appState.searchQuery = "Quillet"
                fixture.controller.performSearch(query: "Quillet")
            },
            page("12-people", "People page with three people, two with confirmed voices") { $0.show(.people) },
            page("13-people-empty", "People page with nobody yet") { $0.show(.people) },
            page("14-timeline", "Timeline: search on top, the figures in one gray line, one-line rows by day and the action bar with its notice") { $0.show(.timeline) },
            page("14b-timeline-action-panel", "Timeline with the action panel open for the selected activity") { fixture in
                fixture.show(.timeline)
                fixture.openPanel = .actions
            },
            page("15-dictations", "Dictations: eight one-line dictations under the search field, Return to copy") { $0.show(.dictations) },
            page("15b-dictations-action-panel", "Dictations with the action panel open: copy, paste to the front app, details and delete") { fixture in
                fixture.show(.dictations)
                fixture.openPanel = .actions
            },
            page("15c-dictations-sync-notice", "Dictations once app formatting is skipped: the iPhone sync notice in the action bar") { fixture in
                // Later shots on this fixture show no Timeline or Dictations page, so the skip may stay.
                _ = fixture.controller.updateConfig { $0.dictationFormattingSetupDismissed = true }
                fixture.show(.dictations)
            },
            page("16-dictations-empty", "Dictations page with none yet") { $0.show(.dictations) },
            page("17-dictionary", "Dictionary with six words, replacements and tags") { $0.show(.dictionary) },
            page("18-dictionary-empty", "Dictionary with no words") { $0.show(.dictionary) },
            page("19-chat", "Chat page, Chat face with no conversation yet") { fixture in
                fixture.appState.chatPageMode = .chat
                fixture.show(.meetingChat)
            },
            page("20-chat-terminal", "Chat page, Terminal face before Start") { fixture in
                fixture.appState.chatPageMode = .terminal
                fixture.show(.meetingChat)
            },
            page("21-insights", "Insights page") { $0.show(.insights) },
            page("22-shortcuts", "Shortcuts page") { $0.show(.shortcuts) },
            page("23-about", "About page") { $0.show(.about) },
            page("24-time-turner", "Time Turner page, experimental and off") { $0.show(.timeTurner) },
            page("25-vidshots", "Vidshots page, experimental, none yet") { $0.show(.vidshots) },
        ]
        let panes: [(SettingsPane, String)] = [
            (.general, "General"), (.dictation, "Dictations"), (.meetings, "Meetings"),
            (.appearance, "Appearance"), (.experimental, "Experimental"),
        ]
        for (index, entry) in panes.enumerated() {
            let number = String(format: "%02d", 26 + index)
            shots.append(page("\(number)-settings-\(entry.0.rawValue)", "Settings, \(entry.1) section") { fixture in
                fixture.appState.selectedSettingsPane = entry.0
                fixture.show(.settings)
            })
        }
        let categories: [(ModelsCategory, String)] = [
            (.dictation, "Dictation"), (.streaming, "Live Meetings"), (.postProcessing, "Cleanup"),
            (.quill, "Quill"), (.cotypist, "Cotypist"),
        ]
        for (index, entry) in categories.enumerated() {
            let number = String(format: "%02d", 31 + index)
            shots.append(page("\(number)-models-\(entry.0.rawValue.lowercased())", "Models page, \(entry.1) category") { fixture in
                fixture.appState.selectedModelsCategory = entry.0
                fixture.show(.models)
            })
        }
        // Full-height pictures of the long pages, drawn from the same states as above.
        for shot in Array(shots) {
            let key = String(shot.name.dropFirst(3))
            guard let size = full(key) else { continue }
            shots.append(.init(name: shot.name + "-full", state: shot.state + ", the whole page", size: size, prepare: shot.prepare, view: shot.view))
        }
        // Later steps need the microphone; the view sends a later step back to Permissions while
        // the test process lacks it, so only the first four steps are drawn.
        let steps: [(Int, String)] = [(0, "welcome"), (1, "model"), (2, "hotkey"), (3, "permissions")]
        for (index, step) in steps.enumerated() {
            let number = String(format: "%02d", 36 + index)
            shots.append(.init(
                name: "\(number)-onboarding-\(step.1)",
                state: "Onboarding, step \(step.0 + 1) of 7 (\(step.1)), for dictation and meetings",
                size: NSSize(width: 640, height: 520),
                view: { fixture in
                    AnyView(OnboardingView(
                        controller: fixture.controller,
                        appState: fixture.appState,
                        initialStep: step.0,
                        initialUserName: "Avery",
                        initialUseCase: .dictationAndMeetings
                    ))
                }
            ))
        }
        shots += [
            sheet("40-sheet-meeting-templates", "Meeting templates sheet, no custom template yet", width: 0) { fixture in
                AnyView(MeetingTemplatesManagerView(appState: fixture.appState, controller: fixture.controller, onClose: {}))
            },
            sheet("41-sheet-cleanup-prompts", "Cleanup presets sheet, the built-in preset", width: 0) { fixture in
                AnyView(TranscriptCleanupPromptsManagerView(appState: fixture.appState, controller: fixture.controller, onClose: {}))
            },
            sheet("42-sheet-new-contact", "New contact sheet, empty", width: 0) { _ in
                AnyView(NewMeetingContactView(onCreated: { _ in }))
            },
            // The list loads after the first layout, so the sheet gets the height it settles at.
            sheet("43-sheet-speaker-assignment", "Name a speaker sheet, three people to pick from", width: 300, size: NSSize(width: 300, height: 300)) { fixture in
                AnyView(MeetingSpeakerAssignmentView(
                    label: "Speaker 3",
                    currentPersonID: nil,
                    databaseURL: fixture.support.appendingPathComponent("muesli.db"),
                    onChoose: { _ in },
                    onCancel: {}
                ))
            },
            sheet("44-sheet-granola-import", "Granola import sheet, the export guide", width: 0) { fixture in
                AnyView(GranolaImportView(controller: fixture.controller))
            },
            sheet("45-sheet-iphone-pairing", "iPhone pairing sheet with an invented code, waiting for the device", width: 0) { _ in
                AnyView(IPhoneBridgeQRCodeSheet(
                    deepLinkURL: URL(string: "muesli://pair?code=FIXTURE")!,
                    installURL: URL(string: "https://example.com/muesli-ios")!,
                    isWaitingForDevice: true
                ))
            },
            // The panel is a fixed 780 by 580 sheet at 100 percent, so its shots are drawn at that size.
            sheet("46-panel-global-search", "Global search panel, nothing typed", width: 780, size: NSSize(width: 780, height: 580)) { fixture in
                AnyView(GlobalSearchPanel(controller: fixture.controller, appState: fixture.appState))
            },
            sheet("46b-panel-global-search-results", "Global search panel, one-line results for a typed word", width: 780, size: NSSize(width: 780, height: 580)) { fixture in
                AnyView(GlobalSearchPanel(controller: fixture.controller, appState: fixture.appState, initialText: "review"))
            },
            sheet("46c-panel-global-search-actions", "Global search panel, results with the action panel open", width: 780, size: NSSize(width: 780, height: 580)) { fixture in
                AnyView(GlobalSearchPanel(controller: fixture.controller, appState: fixture.appState, initialText: "review")
                    .environment(\.meetingsListOpenPanel, .actions))
            },
            sheet("47-sheet-speaker-backfill", "Review older meetings sheet, one meeting to review", width: 0) { fixture in
                AnyView(SpeakerBackfillReviewView(controller: fixture.controller).padding(20))
            },
        ]
        shots += NotchCatalog.shots()
        return shots
    }
}

// MARK: - 5. NOTCH AND FLOATING SURFACES
@MainActor
enum NotchCatalog {
    private static func surface(_ name: String, _ state: String, width: CGFloat = 420, _ view: @escaping () -> AnyView) -> ScreenshotReferenceRenderTests.Shot {
        .init(name: name, state: state, fitWidth: width, view: { _ in
            AnyView(
                view()
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(Color(nsColor: .windowBackgroundColor))
                    .environment(\.muesliZoomExempt, true)
            )
        })
    }

    static func shots() -> [ScreenshotReferenceRenderTests.Shot] {
        [
            surface("48-notch-quill-listening", "Notch instruction preview from Settings, Quill listening", width: 0) {
                AnyView(NotchInstructionPreview(accent: MuesliTheme.accent))
            },
            surface("49-notch-live-instruction", "Notch, a spoken instruction in progress") {
                AnyView(NotchLiveInstructionView(
                    instruction: "Rewrite this paragraph in a friendlier tone",
                    status: "Working",
                    appName: "Notes",
                    appIcon: nil,
                    accent: MuesliTheme.accent,
                    onCollapse: {},
                    onCancel: {}
                ))
            },
            surface("50-notch-live-instruction-review", "Notch, an instruction done and waiting for review") {
                AnyView(NotchLiveInstructionView(
                    instruction: "Rewrite this paragraph in a friendlier tone",
                    status: "Done",
                    appName: "Notes",
                    appIcon: nil,
                    accent: MuesliTheme.accent,
                    requiresReview: true,
                    outcome: .success,
                    onCollapse: {},
                    onCancel: {}
                ))
            },
            surface("51-recording-indicator-styles", "Recording indicator style picker, Classic selected", width: 560) {
                AnyView(RecordingIndicatorStylePicker(selection: .classic, onSelect: { _ in }))
            },
            surface("52-quill-answer", "Quill answer panel", width: 460) {
                AnyView(QuillAssistantView(
                    answer: "The beta ships on Friday to the design partners, and the old export path stays until the migration finishes.",
                    question: "What did we decide about the beta?",
                    contentHeight: 140,
                    onFollowUp: {},
                    onDismiss: {}
                ))
            },
            surface("53-feedback-pill-recording", "Feedback capture pill, recording") {
                AnyView(FeedbackCapturePillView(state: .recording(seconds: 42, deadMicrophone: false)))
            },
            surface("54-feedback-pill-ready", "Feedback capture pill, ready to copy") {
                AnyView(FeedbackCapturePillView(state: .readyToCopy(partial: nil)))
            },
            surface("55-feedback-pill-failed", "Feedback capture pill, failed") {
                AnyView(FeedbackCapturePillView(state: .failed(stage: "Transcription", message: "The model is not loaded.", retainedMedia: true)))
            },
        ]
    }
}

// MARK: - 6. COMPONENTS
@MainActor
enum ComponentCatalog {
    /// One labeled state of a component, the label in a narrow column on the left.
    private struct StateRow<Content: View>: View {
        let label: String
        @ViewBuilder let content: Content

        var body: some View {
            HStack(alignment: .center, spacing: 16) {
                Text(label)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .frame(width: 150, alignment: .leading)
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private static func gallery(_ name: String, _ state: String, width: CGFloat = 640, _ rows: @escaping (Fixture) -> AnyView) -> ScreenshotReferenceRenderTests.Shot {
        .init(name: name, state: state, fitWidth: width, view: { fixture in
            AnyView(
                rows(fixture)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(MuesliTheme.backgroundBase)
            )
        })
    }

    private static func row(_ label: String, @ViewBuilder _ content: () -> some View) -> some View {
        StateRow(label: label, content: content)
    }

    static func shots() -> [ScreenshotReferenceRenderTests.Shot] {
        let kinds: [(MuesliButtonStyle.Kind, String)] = [
            (.primary, "primary"), (.secondary, "secondary"), (.raised, "raised"), (.tinted, "tinted"),
            (.recording, "recording"), (.destructive, "destructive"),
            (.destructiveTinted, "destructiveTinted"), (.quiet, "quiet"),
        ]
        return [
            gallery("buttons", "Every button kind, enabled and disabled") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    ForEach(kinds, id: \.1) { kind in
                        row(kind.1) {
                            HStack(spacing: 12) {
                                Button {} label: { Text("Save changes").padding(.horizontal, 12).frame(minHeight: 28) }
                                    .buttonStyle(.muesli(kind.0))
                                Button {} label: { Text("Disabled").padding(.horizontal, 12).frame(minHeight: 28) }
                                    .buttonStyle(.muesli(kind.0))
                                    .disabled(true)
                                Button {} label: { Image(systemName: "plus").frame(width: 28, height: 28) }
                                    .buttonStyle(.muesli(kind.0, shape: .circle))
                            }
                        }
                    }
                })
            },
            gallery("button-shapes", "Button shapes: rounded, capsule, circle") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("rounded") { Button {} label: { Text("Rounded").padding(.horizontal, 12).frame(minHeight: 28) }.buttonStyle(.muesli(.secondary)) }
                    row("capsule") { Button {} label: { Text("Capsule").padding(.horizontal, 12).frame(minHeight: 28) }.buttonStyle(.muesli(.secondary, shape: .capsule)) }
                    row("circle") { Button {} label: { Image(systemName: "mic.fill").frame(width: 32, height: 32) }.buttonStyle(.muesli(.primary, shape: .circle)) }
                    row("row, flat") { Button {} label: { Text("Full-width row").frame(maxWidth: .infinity, alignment: .leading).padding(8) }.buttonStyle(.muesli(.quiet, compresses: false)) }
                })
            },
            gallery("text-button", "Text-only action") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("caption") { MuesliTextButton("Check again") {} }
                    row("body") { MuesliTextButton("Manage key", font: MuesliTheme.body(), color: MuesliTheme.accentText) {} }
                    row("disabled") { MuesliTextButton("Sign out") {}.disabled(true) }
                })
            },
            gallery("field", "Text field: placeholder, value, focused, invalid, with a symbol") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("placeholder") { TextField("", text: .constant("")).textFieldStyle(.plain).muesliField("Search meetings", value: "", isFocused: false) }
                    row("value") { TextField("", text: .constant("Quillet")).textFieldStyle(.plain).muesliField("Word", value: "Quillet", isFocused: false) }
                    row("focused") { TextField("", text: .constant("Quillet")).textFieldStyle(.plain).muesliField("Word", value: "Quillet", isFocused: true) }
                    row("invalid") { TextField("", text: .constant("0.3x")).textFieldStyle(.plain).muesliField("Threshold", value: "0.3x", isFocused: false, isInvalid: true) }
                    row("leading symbol") { TextField("", text: .constant("")).textFieldStyle(.plain).muesliField("Search", value: "", isFocused: false, leadingSymbol: "magnifyingglass") }
                    row("trailing aligned") { TextField("", text: .constant("250")).textFieldStyle(.plain).muesliField(nil, value: "250", isFocused: false, trailingAligned: true, accessibilityLabel: "Delay").frame(width: 80) }
                })
            },
            gallery("switch", "Switches: on, off, disabled on and off") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("on") { Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent) }
                    row("off") { Toggle("", isOn: .constant(false)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent) }
                    row("disabled on") { Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent).disabled(true) }
                    row("disabled off") { Toggle("", isOn: .constant(false)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent).disabled(true) }
                    row("small") { Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch).controlSize(.small).tint(MuesliTheme.toggleAccent) }
                })
            },
            gallery("segmented-switch", "Segmented switch: regular, compact, with symbols, tinted, disabled") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("regular") { MuesliSegmentedSwitch(options: ["Notes", "Transcript"], selection: .constant("Notes"), accessibilityLabel: "View", title: { $0 }) }
                    row("compact") { MuesliSegmentedSwitch(options: ["Day", "Week", "Month"], selection: .constant("Week"), accessibilityLabel: "Range", size: .compact, title: { $0 }) }
                    row("symbols") { MuesliSegmentedSwitch(options: ["chat", "terminal"], selection: .constant("chat"), accessibilityLabel: "Face", title: { $0.capitalized }, symbol: { $0 == "chat" ? "bubble.left" : "terminal" }) }
                    row("tinted selection") { MuesliSegmentedSwitch(options: ["Notes", "Live"], selection: .constant("Live"), accessibilityLabel: "Pane", selectedKind: .tinted, title: { $0 }) }
                    row("disabled") { MuesliSegmentedSwitch(options: ["Notes", "Transcript"], selection: .constant("Notes"), accessibilityLabel: "View", title: { $0 }).disabled(true) }
                })
            },
            gallery("badge", "Badges in every tone, with a symbol and monospaced") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("neutral") { MuesliBadge(text: "Imported") }
                    row("accent") { MuesliBadge(text: "Default", tone: .accent) }
                    row("success") { MuesliBadge(text: "Downloaded", tone: .success) }
                    row("warning") { MuesliBadge(text: "Needs review", tone: .warning) }
                    row("destructive") { MuesliBadge(text: "Failed", tone: .destructive) }
                    row("symbol") { MuesliBadge(text: "iPhone", tone: .neutral, symbol: "iphone") }
                    row("monospaced") { MuesliBadge(text: "MBP-14", monospaced: true) }
                })
            },
            gallery("chip", "Filter chips on and off") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("on") { Button {} label: { Text("Clients").padding(.horizontal, 10).frame(minHeight: 26) }.buttonStyle(.muesli(.tinted, shape: .capsule)).muesliSelectionOutline(true, radius: 13) }
                    row("off") { Button {} label: { Text("Team").padding(.horizontal, 10).frame(minHeight: 26) }.buttonStyle(.muesli(.quiet, shape: .capsule)) }
                    row("row of chips") {
                        HStack(spacing: 6) {
                            ForEach(["All", "Clients", "Product", "Team"], id: \.self) { tag in
                                Button {} label: { Text(tag).padding(.horizontal, 10).frame(minHeight: 26) }
                                    .buttonStyle(.muesli(tag == "Clients" ? .tinted : .quiet, shape: .capsule))
                            }
                        }
                    }
                })
            },
            gallery("new-feature-badges", "New-feature and sync-origin badges") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("new feature") { NewFeatureBadge(feature: .liveDictation) }
                    row("sync origin") { SyncOriginBadge(label: "iPhone") }
                })
            },
            gallery("card", "Card chrome, default and tight inset") { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("default inset") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Weekly recap").font(MuesliTheme.headline()).foregroundStyle(MuesliTheme.textPrimary)
                            Text("Four meetings and twelve dictations this week.").font(MuesliTheme.callout()).foregroundStyle(MuesliTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .muesliCard()
                    }
                    row("tight inset") {
                        Text("Storage used: 1.2 GB").font(MuesliTheme.callout()).foregroundStyle(MuesliTheme.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .muesliCard(inset: MuesliTheme.spacing8)
                    }
                    row("people card") {
                        PeopleCard {
                            HStack(spacing: 10) {
                                PeopleMonogram(name: "Avery Quinn")
                                Text("Avery Quinn").font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textPrimary)
                            }
                        }
                    }
                })
            },
            gallery("empty-state", "Empty state with and without an action", width: 560) { _ in
                AnyView(VStack(spacing: 24) {
                    MuesliEmptyState(symbol: "waveform", title: "No meetings yet", detail: "Start a recording from the menu bar or join a call.") {
                        Button {} label: { Text("Start recording").padding(.horizontal, 12).frame(minHeight: 28) }.buttonStyle(.muesli(.primary))
                    }
                    MuesliEmptyState(symbol: "book.closed", title: "No words in the dictionary", detail: "Add names and terms the transcriber should spell your way.") { EmptyView() }
                })
            },
            gallery("page-header", "Page title and page header with a subtitle and actions", width: 760) { _ in
                AnyView(VStack(alignment: .leading, spacing: 20) {
                    PageTitle("Dictations")
                    PageHeader("People", subtitle: "Voices Muesli recognizes in your meetings") {
                        Button {} label: { Text("Add person").padding(.horizontal, 12).frame(minHeight: 28) }.buttonStyle(.muesli(.secondary))
                    }
                })
            },
            gallery("settings-rows", "Settings heading, rows with a switch and a menu, and notes in three tones", width: 760) { _ in
                AnyView(VStack(alignment: .leading, spacing: 12) {
                    SettingsSectionHeading(title: "Recording")
                    SettingsRow(label: "Save recordings", description: "Keep the audio of each meeting next to its notes.") {
                        Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent)
                    }
                    SettingsRow(label: "Summary language", description: nil) {
                        Picker("", selection: .constant("English")) { Text("English").tag("English") }.labelsHidden()
                    }
                    SettingsRow(label: "Live dictation", description: "Type as you speak.", newFeature: .liveDictation) {
                        Toggle("", isOn: .constant(false)).labelsHidden().toggleStyle(.switch).tint(MuesliTheme.toggleAccent)
                    }
                    SettingsNote("Recordings stay on this Mac.")
                    SettingsNote("The microphone is in use by another app.", tone: .warning)
                    SettingsNote("The model could not be loaded.", tone: .error)
                })
            },
            gallery("stats-line", "The figures of the Timeline header as one line of gray accessories", width: 640) { _ in
                AnyView(ActivityStatsLine(
                    stats: ActivityStatsLogic.stats(
                        dictation: DictationStats(totalWords: 18_240, totalSessions: 312, averageWordsPerSession: 58.4, averageWPM: 142, currentStreakDays: 6, longestStreakDays: 19),
                        meetings: MeetingStats(totalWords: 96_300, totalMeetings: 41, averageWPM: 151),
                        showsMeetings: true
                    ),
                    onSelect: { _ in }
                ).padding(.vertical, 8))
            },
            gallery("meeting-row", "Meeting rows, unselected, selected and with a saved recording", width: 760) { fixture in
                let saved = fixture.meeting(fixture.playerMeetingID)
                let rows = Array(fixture.appState.meetingRows.prefix(2)) + (saved.map { [$0] } ?? [])
                return AnyView(VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, record in
                        row(["unselected", "selected", "saved recording"][min(index, 2)]) {
                            MuesliListRow(
                                icon: MeetingsListLogic.icon(for: record),
                                title: record.title,
                                accessories: MeetingsListLogic.accessories(for: record, folderName: index == 1 ? "Client projects" : nil),
                                isSelected: index == 1,
                                onSelect: {},
                                onActivate: {}
                            )
                        }
                    }
                })
            },
            gallery("action-bar", "The bottom action bar of a list, with and without a toast, with a notice, and the key caps", width: 760) { fixture in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("count") {
                        MuesliActionBar(title: "Meetings", detail: "8 meetings", primaryLabel: "Open meeting", onAsk: {}, onActions: {})
                    }
                    row("toast") {
                        MuesliActionBar(title: "Meetings", toast: "Moved to Client projects", primaryLabel: "Join & Transcribe", onAsk: {}, onActions: {})
                    }
                    row("notice") {
                        MuesliActionBar(title: "Dictations",
                                        notice: AnyView(ActivityNoticeView(notice: .formatting, appState: fixture.appState,
                                                                           controller: fixture.controller)),
                                        primaryLabel: "Copy", onAsk: {}, onActions: {})
                    }
                    row("key caps") {
                        HStack(spacing: 12) {
                            ForEach(MeetingsBottomEdge.listShortcuts + [MeetingsBottomEdge.stopShortcut, .returnKey, ActivityShortcuts.paste, ActivityShortcuts.details], id: \.self) {
                                MuesliShortcutHint(shortcut: $0)
                            }
                        }
                    }
                })
            },
            gallery("action-panel", "The action panel: sections, icons, shortcuts and a destructive action", width: 400) { _ in
                AnyView(MuesliActionPanel(
                    sections: [
                        MuesliActionSection(id: "meeting", title: "Meeting", actions: [
                            MuesliAction(id: "open", title: "Open meeting", symbol: "arrow.up.right.square", shortcut: .returnKey),
                            MuesliAction(id: "rename", title: "Rename…", symbol: "pencil", shortcut: MeetingsBottomEdge.renameShortcut),
                            MuesliAction(id: "move", title: "Move to folder…", symbol: "folder", shortcut: MeetingsBottomEdge.moveShortcut),
                            MuesliAction(id: "delete", title: "Delete meeting…", symbol: "trash", shortcut: MeetingsBottomEdge.deleteShortcut, role: .destructive),
                        ]),
                        MuesliActionSection(id: "screen", title: "Meetings", actions: [
                            MuesliAction(id: "new", title: "New meeting", symbol: "person.wave.2", shortcut: MeetingsBottomEdge.newMeetingShortcut),
                            MuesliAction(id: "import", title: "Import audio file…", symbol: "square.and.arrow.down", isEnabled: false),
                        ]),
                    ],
                    selectedID: "open",
                    query: .constant(""),
                    onRun: { _ in }
                ))
            },
            gallery("dictation-row", "Dictation rows of one line, unselected, selected and with an app", width: 760) { fixture in
                let entries = Array(fixture.appState.dictationRows.prefix(3)).map(TimelineEntry.dictation)
                return AnyView(VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                        row(["unselected", "selected", "third"][min(index, 2)]) {
                            ActivityRowView(
                                row: ActivityListLogic.row(for: entry, showsKind: false),
                                entry: entry,
                                isSelected: index == 1,
                                isExpanded: false,
                                controller: fixture.controller,
                                onSelect: {},
                                onActivate: {}
                            )
                        }
                    }
                })
            },
            gallery("sidebar", "Sidebar with Meetings selected and its folder open", width: 300) { fixture in
                fixture.show(.meetings)
                return AnyView(SidebarView(appState: fixture.appState, controller: fixture.controller).frame(height: 720))
            },
            gallery("player", "Recording player with a synthetic recording", width: 760) { fixture in
                AnyView(MeetingRecordingPlayerView(recordingPath: fixture.recordingPath))
            },
            gallery("transcript-bubbles", "Transcript lines for you and another speaker", width: 760) { _ in
                let messages = TranscriptChatMessage.messages(from: Fixture.transcript)
                return AnyView(VStack(alignment: .leading, spacing: 4) {
                    ForEach(messages.prefix(4)) { message in
                        TranscriptChatBubble(message: message)
                    }
                })
            },
            gallery("live-transcript-bubbles", "Live transcript lines: final and in progress", width: 560) { _ in
                AnyView(VStack(alignment: .leading, spacing: 8) {
                    LiveTranscriptBubble(speaker: "You", timestamp: "00:04", lines: ["Let us start with the launch checklist."], isUser: true, isPartial: false)
                    LiveTranscriptBubble(speaker: "Others", timestamp: "00:11", lines: ["The store page copy is final."], isUser: false, isPartial: false)
                    LiveTranscriptBubble(speaker: "Others", timestamp: nil, lines: ["And the release note goes out"], isUser: false, isPartial: true)
                })
            },
            gallery("recording-controls", "Pause and resume, stop", width: 560) { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("recording") { RecordingPauseButton(isPaused: false) {} }
                    row("paused") { RecordingPauseButton(isPaused: true) {} }
                    row("stop") { Button {} label: { RecordingControlLabel(title: "Stop", systemImage: "stop.fill") }.buttonStyle(.muesli(.recording)) }
                })
            },
            gallery("preparation-banner", "Meeting preparation banner", width: 760) { _ in
                AnyView(MeetingPreparationBanner(status: "Loading the transcription model", onCancel: {}))
            },
            gallery("people-parts", "Monograms, action label and error lines", width: 640) { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("monograms") {
                        HStack(spacing: 8) {
                            ForEach(Fixture.people, id: \.self) { PeopleMonogram(name: $0) }
                            PeopleMonogram(name: "Avery Quinn", size: PeopleMonogram.headerSize)
                        }
                    }
                    row("action label") { Button {} label: { PeopleActionLabel("Name voice") }.buttonStyle(.muesli(.secondary)) }
                    row("error line") { PeopleErrorLine(message: "The voice could not be saved.") }
                    row("error notice") { PeopleErrorNotice(message: "People could not be loaded.") }
                })
            },
            gallery("dictionary-parts", "Dictionary selection toggle, tags cell and the filter empty state", width: 640) { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("selection on") { DictionarySelectionToggle(isOn: true, label: "Select Quillet") {} }
                    row("selection off") { DictionarySelectionToggle(isOn: false, label: "Select Telodo") {} }
                    row("tags") { DictionaryTagsCell(tags: ["Product", "Clients"], allTags: ["Clients", "Product", "Team"], onAdd: { _ in }, onRemove: { _ in }) }
                    row("no tags") { DictionaryTagsCell(tags: [], allTags: ["Clients", "Product", "Team"], onAdd: { _ in }, onRemove: { _ in }) }
                    row("filter empty") { DictionaryFilterEmptyState(onClear: {}) }
                })
            },
            gallery("small-parts", "Sidebar toggle, chat face switch, waveform mark and app icon", width: 560) { _ in
                AnyView(VStack(alignment: .leading, spacing: 10) {
                    row("sidebar expanded") { SidebarToggleButton(isCollapsed: false) {} }
                    row("sidebar collapsed") { SidebarToggleButton(isCollapsed: true) {} }
                    row("chat face switch") { ChatPageModeSwitch(selection: .constant(.chat)) }
                    row("waveform mark") { MWaveformIcon().frame(width: 24, height: 16).foregroundStyle(MuesliTheme.textPrimary) }
                    row("app icon") { TargetApplicationIconView(appName: "Notes", bundleIdentifier: "com.example.notes") }
                })
            },
        ]
    }
}
