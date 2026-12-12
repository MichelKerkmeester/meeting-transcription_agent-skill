// ───────────────────────────────────────────────────────────────
// MODULE: Activity List Components
// ───────────────────────────────────────────────────────────────
// What the Timeline and Dictations lists share: the selection, panel, toast and delete state with
// its key handling, the one-line row, the details shown under a row, and the action panel overlay.
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import MuesliCore
import AIElementsSwift

// MARK: - 2. LIST MODEL
/// The keyboard state of one Timeline or Dictations list. Each screen keeps one and hands it
/// the order of its rows and the actions of the selected one.
@MainActor
@Observable
final class ActivityListModel {
    var selection: String?
    var scrollTarget: String?
    var panel = MuesliActionPanelState()
    var toast: String?
    var expanded: Set<String> = []
    var deleteTarget: TimelineEntry?
    private var toastGeneration = 0

    func showToast(_ text: String) {
        toast = text
        toastGeneration &+= 1
        let generation = toastGeneration
        AccessibilityNotification.Announcement(text).post()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if toastGeneration == generation { toast = nil }
        }
    }

    func toggleDetails(_ id: String) {
        if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
    }

    /// Runs an action from the panel or its key. One with choices opens its page instead.
    func run(_ action: MuesliAction) {
        guard let action = panel.run(action) else { return }
        action.perform()
    }

    func togglePanel(chrome: MeetingsListChrome) {
        if panel.isOpen {
            panel.close()
        } else {
            chrome.chatPanelOpen = false
            panel.open()
        }
    }

    /// Answers a list key. The screen gets back true when the key was used.
    func handle(
        _ command: MuesliListCommand,
        focus: MuesliKeyRouting.Focus,
        order: [String],
        root: [MuesliActionSection],
        chrome: MeetingsListChrome,
        query: Binding<String>,
        runPrimary: (String) -> Void
    ) -> Bool {
        if panel.isOpen { return handlePanel(command, root: root, chrome: chrome) }
        let current = ActivityListLogic.effectiveSelection(selection, order: order)
        let outcome = ActivityKeyLogic.outcome(for: command, focus: focus, chatOpen: chrome.chatPanelOpen,
                                               hasQuery: !query.wrappedValue.isEmpty, hasRows: !order.isEmpty)
        switch outcome {
        case .moveUp, .moveDown:
            let next = MuesliListSelection.moved(current, in: order, by: outcome == .moveUp ? -1 : 1)
            selection = next
            scrollTarget = next
            return true
        case .runPrimary:
            guard let current else { return false }
            selection = current
            runPrimary(current)
            return true
        case .closeChat:
            chrome.closeChatPanel()
            return true
        case .clearQuery:
            query.wrappedValue = ""
            return true
        case .toggleChat:
            panel.close()
            chrome.toggleChatPanel()
            return true
        case .toggleActions:
            togglePanel(chrome: chrome)
            return true
        case .action(let shortcut):
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: root) else { return false }
            run(action)
            return true
        case .ignore:
            return false
        }
    }

    private func handlePanel(_ command: MuesliListCommand, root: [MuesliActionSection], chrome: MeetingsListChrome) -> Bool {
        switch command {
        case .moveUp, .moveDown:
            panel.move(by: command == .moveUp ? -1 : 1, root: root)
            return true
        case .activate:
            let current = panel.selectedID(root: root)
            if let action = MuesliActionPanelLogic.flattened(panel.visibleSections(root: root)).first(where: { $0.id == current }) {
                run(action)
            }
            return true
        case .escape:
            panel.back()
            return true
        case .shortcut(let shortcut):
            if shortcut == ActivityShortcuts.actions { panel.close(); return true }
            if shortcut == ActivityShortcuts.ask {
                panel.close()
                chrome.toggleChatPanel()
                return true
            }
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: panel.currentSections(root: root)) else { return false }
            run(action)
            return true
        }
    }
}

// MARK: - 3. ROW
/// One activity as one line: the time on the left, the text as the title, app and kind on the
/// right, and its details below it when they are shown.
struct ActivityRowView: View {
    let row: ActivityRow
    let entry: TimelineEntry
    let isSelected: Bool
    let isExpanded: Bool
    let controller: MuesliController
    /// The row's panel actions, offered again on a right click.
    var menuActions: [MuesliAction] = []
    let onSelect: () -> Void
    let onActivate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MuesliListRow(
                icon: row.icon,
                title: row.title,
                leadingText: row.time,
                accessories: row.accessories,
                isSelected: isSelected,
                accessibilityHint: row.primary.label,
                onSelect: onSelect,
                onActivate: onActivate
            )
            .contextMenu {
                ForEach(menuActions) { action in
                    Button(role: action.role == .destructive ? .destructive : nil, action: action.perform) {
                        Label(action.title, systemImage: action.symbol)
                    }
                    .disabled(!action.isEnabled)
                }
            }
            if isExpanded {
                ActivityDetailsView(entry: entry, controller: controller)
                    .padding(.leading, rem(84 + 26))
                    .padding(.trailing, rem(10))
                    .padding(.vertical, rem(8))
            }
        }
    }
}

// MARK: - 4. DETAILS
/// The full text, trace or conversation of a row, shown under it with Command-Y.
struct ActivityDetailsView: View {
    let entry: TimelineEntry
    let controller: MuesliController

    var body: some View {
        switch entry {
        case .dictation(let record):
            DictationDetailView(record: record)
        case .cotypist(let record):
            VStack(alignment: .leading, spacing: rem(4)) {
                ForEach(Array(record.acceptances.enumerated()), id: \.offset) { _, acceptance in
                    (Text(acceptance.contextBefore).foregroundStyle(MuesliTheme.textTertiary)
                        + Text(acceptance.text).foregroundStyle(MuesliTheme.textPrimary).fontWeight(.semibold))
                        .font(MuesliTheme.reading())
                        .lineSpacing(rem(3))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        case .quill(let record):
            QuillConversationDetail(record: record, loadConversation: { await controller.loadQuillConversation(id: record.id) })
        case .meeting, .vidshot:
            EmptyView()
        }
    }
}

/// Every exchange of a Quill conversation, loaded when it is shown.
struct QuillConversationDetail: View {
    let record: QuillConversationRecord
    let loadConversation: () async -> QuillConversationRecord?
    @State private var fullConversation: QuillConversationRecord?
    @State private var loadFailed = false
    @State private var copiedTurn: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: rem(8)) {
            if fullConversation == nil {
                Text(loadFailed ? "Conversation unavailable" : "Loading conversation…")
                    .font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textSecondary)
            }
            ForEach(fullConversation?.turns ?? []) { turn in
                VStack(alignment: .leading, spacing: rem(8)) {
                    Text(turn.question ?? "Question transcript unavailable")
                        .font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textSecondary)
                        .textSelection(.enabled)
                    AIResponse(turn.answer).font(MuesliTheme.body())
                    Button {
                        NSPasteboard.general.clearContents()
                        if NSPasteboard.general.setString(turn.answer, forType: .string) { copiedTurn = turn.id }
                    } label: {
                        HStack(spacing: rem(4)) {
                            AIIcon(copiedTurn == turn.id ? .check : .copy, size: rem(16))
                            Text(copiedTurn == turn.id ? "Copied" : "Copy answer")
                        }
                        .font(MuesliTheme.caption())
                        .frame(minHeight: rem(28))
                    }.buttonStyle(.muesli(.quiet))
                }.padding(.vertical, rem(4))
                if turn.id != fullConversation?.turns.last?.id { Divider() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: QuillTimelineLoadKey(expanded: true, turnCount: record.turnCount, preview: record.turns)) {
            loadFailed = false
            let loaded = await loadConversation()
            guard !Task.isCancelled else { return }
            fullConversation = loaded
            loadFailed = loaded == nil
        }
        .aiElementsTheme(.init(surface: MuesliTheme.backgroundRaised, border: MuesliTheme.surfaceBorder,
            accent: MuesliTheme.accent, muted: MuesliTheme.textSecondary,
            textFont: { MuesliTheme.font(size: $0, weight: $1) },
            heading: MuesliTheme.title3(), subheading: MuesliTheme.headline(),
            metric: { rem($0) }))
    }
}

// MARK: - 5. ACTION PANEL OVERLAY
/// The Command-K panel over the bottom trailing corner of a list; a click beside it closes it.
struct ActivityActionPanelOverlay: View {
    let model: ActivityListModel
    let root: [MuesliActionSection]

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { model.panel.close() }
                .accessibilityHidden(true)
            MuesliActionPanel(
                pageTitle: model.panel.pageTitle,
                sections: model.panel.visibleSections(root: root),
                selectedID: model.panel.selectedID(root: root),
                query: Binding(get: { model.panel.query }, set: { model.panel.query = $0 }),
                onRun: { model.run($0) }
            )
            .padding(.trailing, rem(8))
            .padding(.bottom, rem(6))
        }
        .onChange(of: model.panel.query) { _, _ in model.panel.selection = nil }
    }
}

// MARK: - 6. ROW ACTIONS
extension ActivityListModel {
    /// The panel actions of one row with what each does. `onOpen` opens a meeting or a Vidshot;
    /// a delete waits for the confirmation of `activityDeleteConfirmation`.
    func actions(
        for row: ActivityRow,
        entry: TimelineEntry,
        controller: MuesliController,
        onOpen: @escaping () -> Void
    ) -> [MuesliAction] {
        ActivityActionLogic.items(for: row, entry: entry, isExpanded: expanded.contains(row.id)).map { item in
            MuesliAction(
                id: item.id.rawValue,
                title: item.title,
                symbol: item.symbol,
                shortcut: item.shortcut,
                role: item.isDestructive ? .destructive : .normal,
                isEnabled: item.isEnabled
            ) { [weak self] in
                self?.perform(item.id, row: row, entry: entry, controller: controller, onOpen: onOpen)
            }
        }
    }

    func perform(
        _ id: ActivityActionItem.ID,
        row: ActivityRow,
        entry: TimelineEntry,
        controller: MuesliController,
        onOpen: () -> Void
    ) {
        switch id {
        case .open:
            onOpen()
        case .copy:
            if case .vidshot(let record) = entry {
                Task { @MainActor [weak self] in
                    switch await controller.feedbackCapture.copy(id: record.id) {
                    case .copied: self?.showToast("Copied")
                    case .failed: self?.showToast("Couldn’t copy Vidshot")
                    case .skipped: break
                    }
                }
            } else if let text = row.text, !text.isEmpty {
                controller.copyToClipboard(text)
                showToast("Copied")
            }
        case .paste:
            if let text = row.text, !text.isEmpty { controller.pasteToFrontApp(text) }
        case .details:
            toggleDetails(row.id)
        case .copyTrace:
            if case .dictation(let record) = entry {
                controller.copyToClipboard(ComputerUseTraceFormatter.debugText(for: record))
                showToast("Trace copied")
            }
        case .delete:
            deleteTarget = entry
        }
    }

    /// Return on a row: copy its text or open it.
    func runPrimary(_ row: ActivityRow, entry: TimelineEntry, controller: MuesliController, onOpen: () -> Void) {
        switch row.primary {
        case .open: perform(.open, row: row, entry: entry, controller: controller, onOpen: onOpen)
        case .copy: perform(.copy, row: row, entry: entry, controller: controller, onOpen: onOpen)
        }
    }

    /// Deletes the entry the confirmation asked about.
    func confirmDelete(controller: MuesliController) {
        guard let entry = deleteTarget else { return }
        deleteTarget = nil
        switch entry {
        case .dictation(let record):
            controller.deleteDictation(id: record.id)
            showToast("Dictation deleted")
        case .cotypist(let record):
            controller.deleteCotypistSession(id: record.id)
            showToast("Removed from timeline")
        case .quill(let record):
            controller.deleteQuillConversation(record)
            showToast("Conversation deleted")
        case .vidshot(let record):
            Task { @MainActor [weak self] in
                do {
                    try await controller.feedbackCapture.delete(id: record.id)
                    self?.showToast("Vidshot deleted")
                } catch {
                    self?.showToast("Couldn’t delete Vidshot")
                }
            }
        case .meeting:
            break
        }
    }
}

extension View {
    /// The confirmation every destructive row action waits for.
    func activityDeleteConfirmation(model: ActivityListModel, controller: MuesliController) -> some View {
        let confirmation = model.deleteTarget.map(ActivityActionLogic.deleteConfirmation(for:))
        return alert(
            confirmation?.title ?? "Delete",
            isPresented: Binding(get: { model.deleteTarget != nil }, set: { if !$0 { model.deleteTarget = nil } })
        ) {
            Button(confirmation?.button ?? "Delete", role: .destructive) { model.confirmDelete(controller: controller) }
            Button("Cancel", role: .cancel) { model.deleteTarget = nil }
        } message: {
            Text(confirmation?.message ?? "")
        }
    }
}
