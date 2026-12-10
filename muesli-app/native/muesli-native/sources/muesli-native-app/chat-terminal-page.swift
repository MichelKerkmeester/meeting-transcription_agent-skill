// ───────────────────────────────────────────────────────────────
// MODULE: Chat Terminal Page
// ───────────────────────────────────────────────────────────────
import SwiftUI

/// The two faces of the Chat page. Chat is the meeting chat and Terminal is the agent shell, shown
/// in the same space. The mode is a plain value so a test reaches it without a window.
enum ChatPageMode: String, CaseIterable, Identifiable {
    case chat
    case terminal

    var id: String { rawValue }

    var label: String {
        switch self {
        case .chat: "Chat"
        case .terminal: "Terminal"
        }
    }
}

/// The page behind the Chat sidebar row. It draws the mode switch above either the meeting chat or
/// the agent terminal. Neither face is edited for this: the chat view is the one the dashboard
/// always showed, and the shell belongs to `AgentTerminalSession`, so switching to Chat hides the
/// terminal without ending it and switching back shows the same shell and its output.
struct ChatTerminalPage: View {
    @Bindable var appState: AppState
    let controller: MuesliController

    var body: some View {
        VStack(spacing: 0) {
            modeSwitch
            switch appState.chatPageMode {
            case .chat:
                MeetingChatView(appState: appState, controller: controller, coordinator: controller.meetingChatCoordinator)
                    .id(appState.privateMode)
            case .terminal:
                AgentTerminalScreen(appState: appState, controller: controller)
            }
        }
    }

    private var modeSwitch: some View {
        Picker("Chat page mode", selection: $appState.chatPageMode) {
            ForEach(ChatPageMode.allCases) { mode in
                Text(mode.label).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel("Chat page mode")
        .padding(.vertical, MuesliTheme.spacing8)
        .frame(maxWidth: .infinity)
        .background(MuesliTheme.backgroundBase)
    }
}
