// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal Screen
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI

// MARK: - 2. AGENT TERMINAL SCREEN
/// The Terminal mode of the Chat page. It starts a login shell in the operator's agent folder and nothing
/// before the click on Start, so opening the page, in either mode, never launches a process.
struct AgentTerminalScreen: View {
    let appState: AppState
    let controller: MuesliController
    private let session = AgentTerminalSession.shared
    @State private var notice: AgentTerminalNotice?

    private var folder: String { appState.config.agentTerminalFolder }
    private var skillFolder: String { appState.config.agentTerminalSkillFolder }

    var body: some View {
        switch session.state {
        case .idle:
            AgentTerminalSetupView(
                agentFolder: folder,
                skillFolder: skillFolder,
                notice: notice,
                onChooseAgentFolder: chooseAgentFolder,
                onChooseSkillFolder: chooseSkillFolder,
                onPrepare: prepare,
                onStart: start
            )
        case .running:
            AgentTerminalView(session: session)
        case .exited(let code):
            VStack(spacing: 0) {
                AgentTerminalView(session: session)
                AgentTerminalExitedBar(code: code, onRestart: start)
            }
        }
    }

    private func start() {
        do {
            session.start(plan: try AgentTerminalLaunchPlan.make(config: appState.config))
            notice = nil
        } catch {
            notice = AgentTerminalNotice(message: error.localizedDescription, isError: true)
        }
    }

    private func prepare() {
        do {
            let result = try AgentTerminalFolderPreparer.prepare(folder: folder, skillFolder: skillFolder)
            notice = AgentTerminalNotice(
                message: result.changed
                    ? "Prepared the agent folder. Agents started there find the muesli skill."
                    : "The agent folder was already prepared.",
                isError: false
            )
        } catch {
            notice = AgentTerminalNotice(message: error.localizedDescription, isError: true)
        }
    }

    private func chooseAgentFolder() {
        chooseFolder(title: "Choose the agent folder", current: folder) { path in
            controller.updateConfig { $0.agentTerminalFolder = path }
        }
    }

    private func chooseSkillFolder() {
        chooseFolder(title: "Choose the muesli skill folder", current: skillFolder) { path in
            controller.updateConfig { $0.agentTerminalSkillFolder = path }
        }
    }

    private func chooseFolder(title: String, current: String, onPick: @escaping (String) -> Void) {
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if !current.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: current).deletingLastPathComponent()
        }
        NSApp.activate()
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            panel.beginSheetModal(for: window) { response in
                guard response == .OK, let url = panel.url else { return }
                onPick(url.path)
            }
        } else {
            panel.begin { response in
                guard response == .OK, let url = panel.url else { return }
                onPick(url.path)
            }
        }
    }
}

// MARK: - 3. AGENT TERMINAL NOTICE
/// The outcome of the last Prepare or failed Start, shown under the folders until the next action.
struct AgentTerminalNotice: Equatable {
    let message: String
    let isError: Bool
}

// MARK: - 4. AGENT TERMINAL SETUP VIEW
/// The idle face of the Agent terminal. It takes plain values and closures, so it draws without an
/// app state or a controller, and it starts nothing itself: every action is the caller's closure.
struct AgentTerminalSetupView: View {
    let agentFolder: String
    let skillFolder: String
    let notice: AgentTerminalNotice?
    let onChooseAgentFolder: () -> Void
    let onChooseSkillFolder: () -> Void
    let onPrepare: () -> Void
    let onStart: () -> Void

    /// Wide enough for a home-relative path on one line, narrow enough to read as one column.
    static var columnWidth: CGFloat { rem(560) }
    /// Below this pane width a row's button moves under its text, so the text keeps a readable measure.
    static var compactWidth: CGFloat { rem(480) }
    /// One width for every row action, so Choose, Change and Prepare line up as a single column.
    static var actionWidth: CGFloat { rem(120) }
    /// The row icon tile, which also sets the notice's glyph column so both texts share one edge.
    private static var iconSize: CGFloat { rem(32) }

    private var canPrepare: Bool { !agentFolder.isEmpty && !skillFolder.isEmpty }
    private var canStart: Bool { !agentFolder.isEmpty }

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < Self.compactWidth
            ScrollView {
                column(compact: compact)
                    .frame(maxWidth: Self.columnWidth)
                    .padding(.horizontal, compact ? MuesliTheme.spacing16 : MuesliTheme.pageInset)
                    .padding(.top, MuesliTheme.spacing32)
                    // The extra bottom inset lifts the column a little above the middle, where an
                    // empty state reads as placed rather than dropped.
                    .padding(.bottom, MuesliTheme.spacing32 * 2)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(MuesliTheme.backgroundBase)
        .onChange(of: notice) { _, newNotice in
            // The notice appears away from keyboard focus, so VoiceOver hears it only when told.
            guard let newNotice else { return }
            AccessibilityNotification.Announcement(Self.spokenNotice(newNotice)).post()
        }
    }

    private func column(compact: Bool) -> some View {
        VStack(spacing: MuesliTheme.spacing24) {
            header
            VStack(spacing: MuesliTheme.spacing12) {
                foldersCard(compact: compact)
                if let notice {
                    noticeLine(notice)
                }
            }
            startSection
        }
    }

    // MARK: - 5. HEADER
    private var header: some View {
        VStack(spacing: MuesliTheme.spacing16) {
            Image(systemName: "terminal")
                .font(.system(size: rem(24), weight: .regular))
                .foregroundStyle(MuesliTheme.accentText)
                .frame(width: rem(56), height: rem(56))
                .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge))
                .overlay(
                    RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge)
                        .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                )
                .accessibilityHidden(true)
            VStack(spacing: MuesliTheme.spacing8) {
                Text("Agent terminal")
                    .font(MuesliTheme.title2())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("A shell in your agent folder for claude, opencode or pi. Nothing runs until you click Start.")
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 6. FOLDERS CARD
    private func foldersCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            setupRow(
                symbol: "folder",
                title: "Agent folder",
                detail: "Where the shell opens and your agents work.",
                value: .path(agentFolder),
                compact: compact
            ) {
                // While nothing is chosen this is the screen's next step, so it carries the tint.
                chooseButton(path: agentFolder, folderName: "agent folder", isNextStep: agentFolder.isEmpty, action: onChooseAgentFolder)
            }
            rowDivider
            setupRow(
                symbol: "folder.badge.gearshape",
                title: "Skill folder",
                detail: "The muesli skill your agents use.",
                value: .path(skillFolder),
                compact: compact
            ) {
                chooseButton(path: skillFolder, folderName: "skill folder", isNextStep: false, action: onChooseSkillFolder)
            }
            rowDivider
            setupRow(
                symbol: "link",
                title: "Folder setup",
                detail: canPrepare
                    ? "Adds AGENTS.md and links the muesli skill, so agents started there find it."
                    : "Adds AGENTS.md and links the muesli skill. Choose both folders first.",
                value: .none,
                compact: compact
            ) {
                Button(action: onPrepare) {
                    actionLabel("Prepare folder")
                }
                .buttonStyle(.muesli(.secondary))
                .fixedSize()
                .disabled(!canPrepare)
                .accessibilityLabel("Prepare the agent folder")
            }
        }
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(MuesliTheme.surfaceBorder)
            .frame(height: 1)
            .padding(.leading, MuesliTheme.spacing16 + Self.iconSize + MuesliTheme.spacing12)
            .accessibilityHidden(true)
    }

    /// What a row shows under its description: a chosen path, or nothing for an action row.
    private enum RowValue {
        case path(String)
        case none
    }

    private func setupRow<Action: View>(
        symbol: String,
        title: String,
        detail: String,
        value: RowValue,
        compact: Bool,
        @ViewBuilder action: () -> Action
    ) -> some View {
        let layout = compact
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: MuesliTheme.spacing8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: MuesliTheme.spacing12))
        return layout {
            HStack(alignment: compact ? .top : .center, spacing: MuesliTheme.spacing12) {
                rowIcon(symbol)
                rowText(title: title, detail: detail, value: value)
            }
            action()
                .padding(.leading, compact ? Self.iconSize + MuesliTheme.spacing12 : 0)
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing12)
    }

    /// The glyph stays neutral in every state: whether a step is done is said in words below it,
    /// so the words alone carry it even when accent and secondary text are close in lightness.
    private func rowIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: rem(14), weight: .medium))
            .foregroundStyle(MuesliTheme.textSecondary)
            .frame(width: Self.iconSize, height: Self.iconSize)
            .background(MuesliTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
            .accessibilityHidden(true)
    }

    private func rowText(title: String, detail: String, value: RowValue) -> some View {
        VStack(alignment: .leading, spacing: rem(2)) {
            Text(title)
                .font(MuesliTheme.font(size: 14, weight: .semibold))
                .foregroundStyle(MuesliTheme.textPrimary)
            Text(detail)
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if case .path(let path) = value {
                pathLabel(path)
                    .padding(.top, rem(2))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func pathLabel(_ path: String) -> some View {
        if path.isEmpty {
            Text("Not chosen")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textTertiary)
        } else {
            Text((path as NSString).abbreviatingWithTildeInPath)
                .font(MuesliTheme.font(size: 12, design: .monospaced))
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(path)
                .accessibilityLabel(path)
        }
    }

    private func chooseButton(path: String, folderName: String, isNextStep: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            actionLabel(path.isEmpty ? "Choose…" : "Change…")
        }
        .buttonStyle(.muesli(isNextStep ? .tinted : .secondary))
        .fixedSize()
        .accessibilityLabel(path.isEmpty ? "Choose the \(folderName)" : "Change the \(folderName)")
    }

    private func actionLabel(_ title: String) -> some View {
        Text(title)
            .font(MuesliTheme.font(size: 12, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, MuesliTheme.spacing12)
            .frame(width: Self.actionWidth, height: rem(28))
    }

    // MARK: - 7. NOTICE
    private func noticeLine(_ notice: AgentTerminalNotice) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing12) {
            Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: rem(12), weight: .semibold))
                .frame(width: Self.iconSize)
                .accessibilityHidden(true)
            Text(notice.message)
                .font(MuesliTheme.captionMedium())
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(notice.isError ? MuesliTheme.destructiveText : MuesliTheme.successText)
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            notice.isError ? MuesliTheme.recording.opacity(MuesliTheme.destructiveTintRest) : MuesliTheme.backgroundRaised,
            in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.spokenNotice(notice))
    }

    private static func spokenNotice(_ notice: AgentTerminalNotice) -> String {
        notice.isError ? "Error: \(notice.message)" : notice.message
    }

    // MARK: - 8. START
    private var startSection: some View {
        VStack(spacing: MuesliTheme.spacing8) {
            Button(action: onStart) {
                HStack(spacing: rem(6)) {
                    Image(systemName: "play.fill")
                        .font(.system(size: rem(11), weight: .semibold))
                    Text("Start")
                        .font(MuesliTheme.font(size: 14, weight: .medium))
                }
                .padding(.horizontal, MuesliTheme.spacing24)
                .frame(minWidth: rem(128), minHeight: rem(36))
            }
            .buttonStyle(.muesli(.primary))
            .fixedSize()
            .disabled(!canStart)
            .accessibilityLabel("Start the agent terminal")
            // A disabled control cannot carry a tooltip, so its prerequisite is written under it.
            if !canStart {
                Text("Choose the agent folder to start.")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 9. AGENT TERMINAL EXITED BAR
/// The strip under a shell that has ended. Restart is the caller's closure, so nothing restarts by itself.
struct AgentTerminalExitedBar: View {
    let code: Int32?
    let onRestart: () -> Void

    var body: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            Image(systemName: "stop.circle")
                .font(.system(size: rem(13), weight: .medium))
                .foregroundStyle(MuesliTheme.textTertiary)
                .accessibilityHidden(true)
            Text(code.map { "The shell ended with exit code \($0)." } ?? "The shell ended.")
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textSecondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: MuesliTheme.spacing12)
            Button(action: onRestart) {
                HStack(spacing: rem(6)) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: rem(11), weight: .semibold))
                    Text("Restart")
                        .font(MuesliTheme.font(size: 12, weight: .medium))
                }
                .padding(.horizontal, MuesliTheme.spacing12)
                .frame(height: rem(28))
            }
            .buttonStyle(.muesli(.primary))
            .fixedSize()
            .accessibilityLabel("Restart the agent terminal")
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing8)
        .background(MuesliTheme.backgroundRaised)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(MuesliTheme.surfaceBorder)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }
}
