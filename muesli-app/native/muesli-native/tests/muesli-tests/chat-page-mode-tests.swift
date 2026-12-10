// ───────────────────────────────────────────────────────────────
// MODULE: Chat Page Mode Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

@MainActor
@Suite("Chat page mode")
struct ChatPageModeTests {
    private func makeController() throws -> (MuesliController, URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("chat-page-mode-\(UUID())")
        let store = DictationStore(databaseURL: directory.appendingPathComponent("test.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: directory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: directory))
        return (controller, directory)
    }

    @Test("Chat is the default mode and the switch lists Chat then Terminal")
    func defaultModeAndLabels() {
        #expect(AppState().chatPageMode == .chat)
        #expect(ChatPageMode.allCases == [.chat, .terminal])
        #expect(ChatPageMode.allCases.map(\.label) == ["Chat", "Terminal"])
    }

    @Test("The chosen mode survives a trip to another page and back")
    func modeSurvivesPageChange() {
        let state = AppState()
        state.selectedTab = .meetingChat
        state.chatPageMode = .terminal
        state.selectedTab = .meetings
        state.selectedTab = .meetingChat
        #expect(state.chatPageMode == .terminal)
    }

    @Test("An entry that opens the chat by intent shows Chat, and the index entry keeps the mode")
    func entriesSetOrKeepTheMode() throws {
        let (controller, directory) = try makeController()
        defer { try? FileManager.default.removeItem(at: directory) }
        controller.appState.chatPageMode = .terminal
        controller.appState.selectedTab = .timeline

        controller.showMeetingChatIndex()
        #expect(controller.appState.selectedTab == .meetingChat)
        #expect(controller.appState.chatPageMode == .terminal)

        controller.appState.selectedTab = .timeline
        controller.showMeetingChat()
        #expect(controller.appState.selectedTab == .meetingChat)
        #expect(controller.appState.chatPageMode == .chat)
    }
}
