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
        ChatPageModeSwitch(selection: $appState.chatPageMode)
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity)
            .background(MuesliTheme.backgroundBase)
    }
}

/// The Chat / Terminal switch. The selected segment is the app's primary button, the same fill
/// and label as Record Voice Note.
struct ChatPageModeSwitch: View {
    @Binding var selection: ChatPageMode

    var body: some View {
        MuesliSegmentedSwitch(
            selection: $selection,
            accessibilityLabel: "Chat page mode",
            title: \.label,
            symbol: { $0.symbolName }
        )
    }
}

extension ChatPageMode {
    var symbolName: String {
        switch self {
        case .chat: "bubble.left.and.bubble.right"
        case .terminal: "terminal"
        }
    }
}
