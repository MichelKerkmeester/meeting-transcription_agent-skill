// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Detail View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Combine
import SwiftUI
import MuesliCore

// MARK: - 2. MEETING DOCUMENT MODE
enum MeetingDocumentMode: Hashable {
    case notes
    case transcript
}

// MARK: - 3. MEETING NOTES SOURCE
enum MeetingNotesSource {
    case summary
    case manual
}

// MARK: - 4. RECORDING CONTENT MODE
private enum RecordingContentMode: Hashable {
    case notes
    case live
}

// MARK: - 5. MANUAL NOTES SAVE STATUS
private enum ManualNotesSaveStatus {
    case saved
    case saving

    var label: String {
        switch self {
        case .saved: return "Saved"
        case .saving: return "Saving..."
        }
    }
}

// MARK: - 6. MEETING HEADER LAYOUT
enum MeetingHeaderLayout {
    static var contextControlHeight: CGFloat { rem(28) }
}

// MARK: - 7. COMPACT MEETING FORMATTING POLICY
enum CompactMeetingFormattingPolicy {
    static func showsFormattingControls(for status: MeetingStatus, isPreparing: Bool) -> Bool {
        switch status {
        case .recording:
            return !isPreparing
        case .noteOnly:
            return true
        case .processing, .completed, .failed:
            return false
        }
    }
}

// MARK: - 8. RESPONSIVE HORIZONTAL LAYOUT
struct ResponsiveHorizontalLayout<Wide: View, Compact: View>: View {
    let wideIdentifier: String
    let compactIdentifier: String
    @ViewBuilder let wide: () -> Wide
    @ViewBuilder let compact: () -> Compact

    var body: some View {
        ViewThatFits(in: .horizontal) {
            wide()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(wideIdentifier)
            compact()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(compactIdentifier)
        }
    }
}

// MARK: - 9. LIVE TRANSCRIPT SECTION
// Wrapper views that isolate observation of liveMeetingTranscript.
// Without these, MeetingDetailView.body would observe the property and
// re-evaluate on every chunk (every ~5s), re-rendering the entire detail view.
// Each wrapper is the sole observer — MeetingDetailView passes appState by
// reference and never reads liveMeetingTranscript in its own body.
private struct LiveTranscriptSection: View {
    let appState: AppState
    let transcriptPrefix: String

    var body: some View {
        LiveTranscriptView(
            transcript: MeetingResumePolicy.combinedResumeTranscript(
                prior: transcriptPrefix,
                new: appState.liveMeetingTranscript
            ),
            partialYou: appState.liveMeetingPartialYou,
            partialOthers: appState.liveMeetingPartialOthers
        )
    }
}

// MARK: - REGENERATE UNDO

/// Keeps the notes a regenerate is about to replace so they can be put back.
struct MeetingRegenerateUndo: Equatable {
    private(set) var meetingID: Int64?
    private(set) var previousNotes: String?

    /// Keeps the notes a regenerate is about to replace. Blank notes are not kept: there is nothing to restore.
    mutating func capture(meetingID: Int64, notes: String) {
        guard !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        self.meetingID = meetingID
        previousNotes = notes
    }

    /// The notes to restore for this meeting, or nil when there is nothing to restore here.
    func restorableNotes(for meetingID: Int64, currentNotes: String) -> String? {
        guard self.meetingID == meetingID, let previousNotes, previousNotes != currentNotes else { return nil }
        return previousNotes
    }

    mutating func clear() {
        meetingID = nil
        previousNotes = nil
    }
}

// MARK: - SEARCH TARGET

/// One global search result opening a meeting: which meeting, and the words the
/// operator typed. Holding the words lets the meeting show the text that matched.
struct MeetingSearchTarget: Equatable {
    let meetingID: Int64
    let query: String

    private static let searchOptions: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// The place in the meeting the reader lands on. Notes are searched before the
    /// transcript because a summary is what the reader reads first. When the whole
    /// phrase is gone, the longest word of three or more letters is enough to land
    /// on: the phrase is usually a fragment the notes were rewritten from.
    static func locate(query: String, notes: String, transcript: String) -> MeetingSearchLocation {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .none }
        if let range = matchRange(of: trimmed, in: notes) { return .notes(range) }
        if matchRange(of: trimmed, in: transcript) != nil { return .transcript(trimmed) }
        for word in searchableWords(in: trimmed) {
            if let range = matchRange(of: word, in: notes) { return .notes(range) }
            if matchRange(of: word, in: transcript) != nil { return .transcript(word) }
        }
        return .none
    }

    private static func matchRange(of text: String, in haystack: String) -> NSRange? {
        let range = (haystack as NSString).range(of: text, options: searchOptions)
        return range.location == NSNotFound ? nil : range
    }

    /// Longest first, and query order between words of the same length.
    private static func searchableWords(in query: String) -> [String] {
        let words = query
            .components(separatedBy: .whitespacesAndNewlines)
            .map { (word: $0, letters: $0.filter(\.isLetter).count) }
            .filter { $0.letters >= 3 }
        return words.enumerated()
            .sorted { left, right in
                if left.element.letters != right.element.letters { return left.element.letters > right.element.letters }
                return left.offset < right.offset
            }
            .map { $0.element.word }
    }
}

enum MeetingSearchLocation: Equatable {
    case notes(NSRange)
    case transcript(String)
    case none
}

// MARK: - 10. MEETING DETAIL VIEW
struct MeetingDetailView: View {
    let meeting: MeetingRecord?
    let controller: MuesliController
    let appState: AppState
    let onBack: (() -> Void)?
    let backLabel: String
    /// Shared with the dashboard, which draws the action bar and the one chat composer.
    let chrome: MeetingsListChrome?
    /// Stands in for the read of the shown meeting's speaker names.
    var speakerNamesLoader: MeetingSpeakerNamesLoader? = nil
    /// Receives the markdown the notes pane is given.
    var notesPaneProbe: (@MainActor (String) -> Void)? = nil
    /// Receives the shown meeting and the meeting of the names model the transcript is given.
    var transcriptNamesProbe: (@MainActor (Int64, Int64?) -> Void)? = nil
    /// Receives the name of each speaker-name notification the view handles and whether it ran on the main thread.
    var speakerNameChangeProbe: (@MainActor (Notification.Name, Bool) -> Void)? = nil
    @Environment(\.usesCompactQuickNotes) private var usesCompactQuickNotes
    @Environment(\.meetingsListOpenPanel) private var openPanelOnAppear
    @State private var panel = MuesliActionPanelState()
    @State private var toast: String?
    @State private var toastGeneration = 0
    @State private var renameText = ""
    @State private var showRename = false
    @State private var peopleOpenRequest = 0
    @State private var panelNewFolder = false
    @State private var panelNewFolderName = ""
    @State private var peopleNames: [String] = []
    @State private var showRecordingDetails = false
    @State private var speakerNameChanges = 0
    @State private var hasNotesSelection = false
    @State private var showsMyNotes = false
    private var isInProgress: Bool { meeting?.status == .recording || meeting?.status == .processing }
    @State private var isSummarizing = false
    private var isRetranscribing: Bool {
        guard let id = meeting?.id else { return false }
        return appState.meetingRetranscriptions[id]?.isRunning == true
    }
    @State private var isEditingNotes = false
    @State private var isEditingTranscript = false
    @State private var editableTitle: String
    @State private var editableNotes: String
    @State private var editingNotesCitation: MeetingChatCitation?
    @State private var editingNotesSource: MeetingNotesSource?
    @State private var editableTranscript: String
    @State private var editableManualNotes: String
    @State private var loadedMeetingID: Int64?
    @State private var manualNotesSaveStatus: ManualNotesSaveStatus = .saved
    @State private var manualEditorCommand: MarkdownEditorCommand?
    @State private var pendingTemplateID: String
    @State private var regenerateUndo = MeetingRegenerateUndo()
    @State private var documentMode: MeetingDocumentMode
    // The line global search landed on, and the words the transcript find bar keeps
    // showing after that landing. Both belong to one visit, not to the meeting.
    @State private var searchHighlight: NSRange?
    @State private var searchFindQuery: String?
    @State private var transcriptFindFocus = 0
    // One transport for the saved recording, so a transcript line can drive the player that
    // sits in the header above it. It is held, not observed: the player and the rows observe
    // it, so the clock ticks never re-evaluate this whole view.
    @State private var playback = MeetingPlaybackModel()
    @State private var recordingMode: RecordingContentMode = .notes
    @State private var recordingContentWidth: CGFloat = 0
    @State private var titleSaveTask: DispatchWorkItem?
    @State private var notesSaveTask: DispatchWorkItem?
    @State private var transcriptSaveTask: DispatchWorkItem?
    @State private var manualNotesSaveStatusTask: DispatchWorkItem?
    @State private var summaryErrorMessage: String?
    @State private var retranscriptionErrorMessage: String?
    @State private var pendingRetranscriptionBackend: BackendOption?
    @State private var showDeleteConfirmation = false
    @State private var transcriptResummaryPromptMeetingID: Int64?
    @State private var transcriptEditOriginalTranscript: String?
    @State private var transcriptEditHadStructuredNotes = false
    @State private var showFolderPopover = false
    @State private var showNewFolderPrompt = false
    @State private var newFolderName = ""
    @State private var threadContext: MeetingThreadContext?
    @State private var speakerNames: MeetingSpeakerNamesModel?
    @State private var droppedSpeakerNames: MeetingDroppedSpeakerNamesModel?

    init(
        meeting: MeetingRecord?,
        controller: MuesliController,
        appState: AppState,
        onBack: (() -> Void)? = nil,
        backLabel: String = "Back to Meetings",
        chrome: MeetingsListChrome? = nil
    ) {
        self.meeting = meeting
        self.controller = controller
        self.appState = appState
        self.onBack = onBack
        self.backLabel = backLabel
        self.chrome = chrome
        let sourceTarget = appState.meetingChatDocumentTarget
        let initialTemplateID = meeting.map { controller.meetingTemplateSnapshot(for: $0).id } ?? controller.defaultMeetingTemplate().id
        _editableTitle = State(initialValue: meeting?.title ?? "")
        _editableNotes = State(initialValue: meeting.map { Self.notesContent(for: $0, citation: sourceTarget?.citation) } ?? "")
        _editableTranscript = State(initialValue: meeting?.rawTranscript ?? "")
        _editableManualNotes = State(initialValue: meeting?.manualNotes ?? "")
        _loadedMeetingID = State(initialValue: meeting?.id)
        _pendingTemplateID = State(initialValue: initialTemplateID)
        if let sourceTarget, let meeting, sourceTarget.citation.meetingID == meeting.id {
            _documentMode = State(initialValue: sourceTarget.showsTranscript ? .transcript : .notes)
        } else {
            _documentMode = State(initialValue: meeting.map(Self.defaultDocumentMode(for:)) ?? .notes)
        }
    }

    var body: some View {
        meetingDocument
            // Command F reaches a running recording as well, but only a finished meeting
            // has a transcript to search, so the others keep their current document.
            .onChange(of: appState.transcriptFindRequest) { _, _ in focusTranscriptFind() }
    }

    private var meetingDocument: some View {
        Group {
            if let meeting {
                pageAlerts(pageKeyboard(
                    VStack(alignment: .leading, spacing: 0) {
                        header(meeting)

                        retranscriptionStatus(for: meeting)

                        if let target = appState.meetingChatDocumentTarget, target.citation.meetingID == meeting.id {
                            VStack(alignment: .leading, spacing: rem(6)) {
                                Text("Referenced passage · \(target.citation.kind.label)").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                                Text(SpeakerNameCitationText.excerpt(
                                    for: target.citation,
                                    currentTranscript: meeting.rawTranscript,
                                    names: speakerNames?.meetingID == meeting.id ? (speakerNames?.names ?? [:]) : [:]
                                )).textSelection(.enabled)
                                if target.locate(in: citationText(meeting, kind: target.citation.kind)) == nil {
                                    Text("The exact passage has changed. This is the original excerpt from the answer.").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.warningText)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(rem(16)).background(MuesliTheme.surfaceSelected)
                        }

                        Rectangle()
                            .fill(MuesliTheme.listHairline)
                            .frame(height: 1)
                            .accessibilityHidden(true)

                        content(for: meeting)
                            .contentShape(Rectangle())
                            .clipped()
                    }
                    .background(MuesliTheme.backgroundBase),
                    meeting: meeting), meeting: meeting)
                .onAppear {
                    threadContext = controller.meetingThreadContext(for: meeting.id)
                    if controller.canUseSummaryProvider(.openRouter) {
                        controller.loadOpenRouterModels(.text)
                    }
                }
                .onChange(of: meeting.id) { _, _ in
                    searchHighlight = nil
                    searchFindQuery = nil
                    syncLocalState(with: meeting)
                }
                .onChange(of: meeting.status) { _, _ in
                    syncLocalState(with: meeting)
                }
                .onChange(of: appState.meetingNotesFocusRequest) { _, _ in
                    recordingMode = .notes
                }
                .onChange(of: meeting.manualNotes) { _, _ in
                    syncManualNotesState(with: meeting)
                }
                .onChange(of: showsMyNotes) { _, _ in
                    guard !isEditingNotes else { return }
                    editableNotes = Self.notesContent(for: meeting, citation: citationTarget(for: meeting)?.citation, showsMyNotes: showsMyNotes)
                }
                .task(id: MeetingSpeakerNamesModel.LoadKey(meetingID: meeting.id, transcript: meeting.rawTranscript)) {
                    // Switching meetings cancels this task, and a read that finishes late must not overwrite the new meeting's names.
                    let changesBeforeRead = speakerNameChanges
                    guard let names = await MeetingSpeakerNamesModel.loadedUnlessCancelled(meetingID: meeting.id, controller: controller, load: speakerNamesLoader) else { return }
                    speakerNames = names
                    let droppedNames = await MeetingDroppedSpeakerNamesModel.loaded(meetingID: meeting.id, transcript: meeting.rawTranscript, controller: controller)
                    if !Task.isCancelled {
                        droppedSpeakerNames = droppedNames
                        // A change that arrived during the read found no model to reload.
                        if speakerNameChanges != changesBeforeRead {
                            await reloadSpeakerNames(for: meeting.id)
                        }
                    }
                }
                // A rename elsewhere, a merge on the People page or an edit in another window changes the shown names.
                .onReceive(NotificationCenter.default.publisher(for: SpeakerNameChanges.didChange).receive(on: DispatchQueue.main)) { _ in
                    speakerNameChangeProbe?(SpeakerNameChanges.didChange, Thread.isMainThread)
                    speakerNameChanges += 1
                    Task { await reloadSpeakerNames(for: meeting.id) }
                }
                .onReceive(NotificationCenter.default.publisher(for: .meetingParticipantsDidChange).receive(on: DispatchQueue.main)) { _ in
                    speakerNameChangeProbe?(.meetingParticipantsDidChange, Thread.isMainThread)
                    speakerNameChanges += 1
                    Task { await reloadSpeakerNames(for: meeting.id) }
                    Task { await reloadPeople(meetingID: meeting.id) }
                }
                .onChange(of: appState.config.customMeetingTemplates) { _, _ in
                    syncPendingTemplateSelectionIfNeeded(for: meeting)
                }
                // A search that opens this meeting runs after the first render, and the
                // request carries the words that have to be shown once the text is on screen.
                .task(id: appState.meetingSearchTarget) {
                    applySearchTarget(for: meeting)
                }
            } else {
                VStack(spacing: MuesliTheme.spacing12) {
                    Text("No meeting selected")
                        .font(MuesliTheme.title3())
                        .foregroundStyle(MuesliTheme.textSecondary)
                    Text("Choose a meeting from the Meetings browser to open it here.")
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(MuesliTheme.backgroundBase)
            }
        }
        .alert("Couldn't Save Summary", isPresented: summaryErrorBinding) {
            Button("OK", role: .cancel) {
                summaryErrorMessage = nil
            }
        } message: {
            Text(summaryErrorMessage ?? "The updated meeting notes could not be saved.")
        }
        .confirmationDialog("Re-transcribe saved recording?", isPresented: Binding(
            get: { pendingRetranscriptionBackend != nil },
            set: { if !$0 { pendingRetranscriptionBackend = nil } }
        ), titleVisibility: .visible) {
            Button("Re-transcribe") {
                if let model = pendingRetranscriptionBackend, let meeting {
                    controller.retranscribe(meeting: controller.meeting(id: meeting.id) ?? meeting, backend: model) { result in
                        if case .failure(let error) = result, appState.meetingRetranscriptions[meeting.id] == nil {
                            retranscriptionErrorMessage = error.localizedDescription
                        }
                    }
                }
                pendingRetranscriptionBackend = nil
            }
            Button("Cancel", role: .cancel) { pendingRetranscriptionBackend = nil }
        } message: {
            Text("Replaces the transcript and regenerates notes from the saved audio. Written notes are retained. A resumed meeting's recording may cover only its latest session; audio that was not saved cannot be recovered. Processing continues while you navigate elsewhere, but not after quitting muesli.")
        }
        .alert("Couldn't Re-transcribe Meeting", isPresented: retranscriptionErrorBinding) {
            Button("OK", role: .cancel) {
                retranscriptionErrorMessage = nil
            }
        } message: {
            Text(retranscriptionErrorMessage ?? "The saved recording could not be re-transcribed.")
        }
        .alert("Re-summarize Notes?", isPresented: transcriptResummaryPromptBinding) {
            if hasApiKey {
                Button("Re-summarize") {
                    resummarizeAfterTranscriptEdit()
                }
            } else {
                Button("Configure \(appState.selectedMeetingSummaryBackend.label) in Settings…") {
                    transcriptResummaryPromptMeetingID = nil
                    controller.openHistoryWindow(tab: .settings)
                }
            }
            Button("Not Now", role: .cancel) {
                transcriptResummaryPromptMeetingID = nil
            }
        } message: {
            if hasApiKey {
                Text("Your transcript edits may change the generated notes. Re-summarize now to update them from the edited transcript.")
            } else {
                Text("Your transcript edits were saved. Configure \(appState.selectedMeetingSummaryBackend.label) to regenerate notes. Existing notes are kept.")
            }
        }
        .alert("Delete Meeting", isPresented: $showDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                if let meeting {
                    controller.deleteMeeting(id: meeting.id)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete this meeting? Saved notes, transcript, and any retained recording will be removed.")
        }
    }

    @ViewBuilder
    private func header(_ meeting: MeetingRecord) -> some View {
        if usesCompactQuickNotes {
            compactQuickNotesHeader(meeting)
            MeetingMediaView(meeting: meeting, controller: controller, appState: appState, showsStartControl: !isInProgress, playback: isInProgress ? nil : playback)
                .padding(.horizontal, rem(20))
        } else {
            slimHeader(meeting)
        }
    }

    private func compactQuickNotesHeader(_ meeting: MeetingRecord) -> some View {
        let appliedTemplate = controller.meetingTemplateSnapshot(for: meeting)
        return VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            HStack(alignment: .center, spacing: MuesliTheme.spacing8) {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: rem(12), weight: .semibold))
                            .frame(width: rem(30), height: rem(30))
                    }
                    .buttonStyle(.muesli(.secondary, shape: .circle))
                    .help(backLabel)
                    .accessibilityLabel(backLabel)
                }

                VStack(alignment: .leading, spacing: rem(2)) {
                    MarqueeTitleTextField(
                        text: $editableTitle,
                        // A point size for MuesliTheme.font(size:), which applies the zoom itself.
                        titleSize: 24,
                        onSubmit: {
                            controller.updateMeetingTitle(id: meeting.id, title: editableTitle)
                        },
                        onTextChange: {
                            debounceSaveTitle(meetingID: meeting.id)
                        }
                    )

                    HStack(spacing: rem(6)) {
                        metadataItem(
                            systemImage: "calendar",
                            text: (meeting.source == .granolaImport ? "Created " : "") + MeetingBrowserLogic.formatStartTime(meeting.startTime)
                        )
                        if meeting.source != .granolaImport && !isInProgress {
                            metadataDivider
                            metadataItem(systemImage: "clock", text: formatDuration(meeting.durationSeconds))
                        }
                    }
                    .lineLimit(1)
                }
                .layoutPriority(1)

                if showsManualNotesEditor(for: meeting) {
                    recordingRecoveryHeaderAction(for: meeting)
                    compactRecordingControls(for: meeting)
                } else {
                    compactHeaderActions(for: meeting, appliedTemplate: appliedTemplate)
                }
            }

            if isInProgress {
                recordingContextRow(for: meeting)
                detailModePicker(for: meeting)
            } else {
                HStack(alignment: .center, spacing: MuesliTheme.spacing8) {
                    folderPill(for: meeting)
                        .frame(maxWidth: rem(150))
                    if CompactMeetingFormattingPolicy.showsFormattingControls(
                        for: meeting.status,
                        isPreparing: isPreparingThisMeeting(meeting)
                    ) {
                        compactFormattingToolbar
                            .disabled(!canEditManualNotes(for: meeting))
                    } else {
                        MeetingParticipantsView(meetingID: meeting.id, controller: controller)
                            .frame(maxWidth: rem(150))
                    }
                    Spacer(minLength: 0)
                    detailModePicker(for: meeting)
                }
            }

            threadBreadcrumb

            activeMeetingAudioWarningBanner(for: meeting)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, rem(20))
        .padding(.vertical, rem(12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("meeting.header.compact")
    }

    @ViewBuilder
    private func compactRecordingControls(for meeting: MeetingRecord) -> some View {
        recordingControlGroup(for: meeting)
    }

    private var compactFormattingToolbar: some View {
        HStack(spacing: rem(4)) {
            markdownToolbarButton(systemImage: "textformat.size", label: "Heading") {
                manualEditorCommand = MarkdownEditorCommand(kind: .heading)
            }
            markdownToolbarButton(systemImage: "bold", label: "Bold") {
                manualEditorCommand = MarkdownEditorCommand(kind: .bold)
            }
            markdownToolbarButton(systemImage: "list.bullet", label: "Bullet") {
                manualEditorCommand = MarkdownEditorCommand(kind: .bullet)
            }
            markdownToolbarButton(systemImage: "checklist", label: "Checkbox") {
                manualEditorCommand = MarkdownEditorCommand(kind: .checkbox)
            }
        }
        .padding(rem(2))
        .background(MuesliTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .fixedSize()
    }

    private func metadataItem(systemImage: String, text: String) -> some View {
        HStack(spacing: rem(6)) {
            Image(systemName: systemImage)
                .font(.system(size: rem(10), weight: .medium))
            Text(text)
                .font(MuesliTheme.callout())
                .monospacedDigit()
        }
        .foregroundStyle(MuesliTheme.textSecondary)
    }

    private var metadataDivider: some View {
        Text("·")
            .font(MuesliTheme.callout())
            .foregroundStyle(MuesliTheme.textTertiary)
    }

    // The content width, at actual size, that still leaves both recording panes room to read.
    private static let sideBySideMinimumContentWidth: CGFloat = 880

    /// True when the recording pane this wide can show the notes and the live transcript at once.
    /// The threshold is a layout width, so it scales with the zoom: the switch has to land at the
    /// same point in the layout at every zoom step, not when the type grows under it.
    static func usesRecordingSideBySide(contentWidth: CGFloat, zoomFactor: CGFloat) -> Bool {
        guard contentWidth > 0 else { return false }
        return contentWidth >= sideBySideMinimumContentWidth * zoomFactor
    }

    /// Derived rather than stored, because a zoom step moves the threshold without changing this
    /// container's width, and a stored answer would hold the old layout until the window resized.
    private var recordingSideBySide: Bool {
        Self.usesRecordingSideBySide(contentWidth: recordingContentWidth, zoomFactor: rem(1))
    }

    @ViewBuilder
    private func detailModePicker(for meeting: MeetingRecord) -> some View {
        if meeting.status == .recording, showsManualNotesEditor(for: meeting) {
            // Side by side already shows both panes, so there is nothing to switch between.
            if !recordingSideBySide {
                recordingModePicker
            }
        } else if !showsManualNotesEditor(for: meeting) {
            documentModePicker
        }
    }

    // Both recording layouts draw the same notes view, so the pane keeps its state and behavior
    // whichever way it is laid out.
    @ViewBuilder
    private func recordingNotes(
        for meeting: MeetingRecord,
        persistedNotes: String,
        hasPersistedNotes: Bool,
        isEditable: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            if hasPersistedNotes {
                MeetingNotesView(markdown: persistedNotes)
                    .frame(maxWidth: MuesliTheme.pageMaxWidth, maxHeight: .infinity, alignment: .topLeading)
                    .background(MuesliTheme.backgroundBase)
                    .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                    .overlay(
                        RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                            .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                    )
            }

            VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                MarkdownRichTextEditor(
                    text: $editableManualNotes,
                    command: $manualEditorCommand,
                    shouldFocus: isEditable,
                    isEditable: isEditable,
                    onTextChange: { notes in
                        guard isEditable else { return }
                        saveManualNotes(meetingID: meeting.id, notes: notes)
                    },
                    onSelectionChange: { hasNotesSelection = $0 }
                )
                .background(MuesliTheme.backgroundBase)
                .frame(maxHeight: hasPersistedNotes ? rem(260) : .infinity)
                .manualNotesEditorChrome(compact: false)
                .overlay(alignment: .bottomLeading) {
                    if manualNotesSaveStatus == .saving {
                        Text(manualNotesSaveStatus.label)
                            .font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textTertiary)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if isEditable {
                        Group {
                            if hasNotesSelection {
                                compactFormattingToolbar
                            } else {
                                Menu {
                                    Button("Heading") { manualEditorCommand = MarkdownEditorCommand(kind: .heading) }
                                    Button("Bold") { manualEditorCommand = MarkdownEditorCommand(kind: .bold) }
                                    Button("Bullet") { manualEditorCommand = MarkdownEditorCommand(kind: .bullet) }
                                    Button("Checkbox") { manualEditorCommand = MarkdownEditorCommand(kind: .checkbox) }
                                } label: {
                                    MuesliTheme.menuLabelSymbol("textformat")
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize()
                                .help("Format notes")
                                .accessibilityLabel("Format notes")
                            }
                        }
                        .padding(rem(6))
                        .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(8)))
                        .padding(rem(6))
                    }
                }
            }
            .frame(maxWidth: MuesliTheme.pageMaxWidth, maxHeight: hasPersistedNotes ? nil : .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func content(for meeting: MeetingRecord) -> some View {
        if showsManualNotesEditor(for: meeting) {
            if meeting.status == .recording {
                let isManualNotesEditable = canEditManualNotes(for: meeting)
                let persistedNotes = Self.notesContent(for: meeting)
                let hasPersistedNotes = !meeting.formattedNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || !meeting.rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Group {
                    if recordingSideBySide {
                        HStack(alignment: .top, spacing: MuesliTheme.spacing16) {
                            recordingNotes(
                                for: meeting,
                                persistedNotes: persistedNotes,
                                hasPersistedNotes: hasPersistedNotes,
                                isEditable: isManualNotesEditable
                            )
                            .frame(maxWidth: .infinity)

                            LiveTranscriptSection(appState: appState, transcriptPrefix: meeting.rawTranscript)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
                        }
                        .padding(.horizontal, usesCompactQuickNotes ? rem(24) : rem(40))
                        .padding(.top, usesCompactQuickNotes ? 0 : rem(12))
                        .padding(.bottom, rem(24))
                    } else {
                        ZStack {
                            recordingNotes(
                                for: meeting,
                                persistedNotes: persistedNotes,
                                hasPersistedNotes: hasPersistedNotes,
                                isEditable: isManualNotesEditable
                            )
                            .padding(.horizontal, usesCompactQuickNotes ? rem(24) : rem(40))
                            .padding(.top, usesCompactQuickNotes ? 0 : rem(12))
                            .padding(.bottom, rem(24))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .opacity(recordingMode == .notes ? 1 : 0)
                            .allowsHitTesting(recordingMode == .notes)
                            .accessibilityHidden(recordingMode != .notes)

                            LiveTranscriptSection(appState: appState, transcriptPrefix: meeting.rawTranscript)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .opacity(recordingMode == .live ? 1 : 0)
                                .allowsHitTesting(recordingMode == .live)
                                .accessibilityHidden(recordingMode != .live)

                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { geometry in
                    geometry.size.width
                } action: { width in
                    recordingContentWidth = width
                }
            } else {
                let isManualNotesEditable = canEditManualNotes(for: meeting)
                VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                    if !usesCompactQuickNotes {
                        manualNotesToolbar(for: meeting)
                            .disabled(!isManualNotesEditable)
                    }

                    MarkdownRichTextEditor(
                        text: $editableManualNotes,
                        command: $manualEditorCommand,
                        shouldFocus: false,
                        isEditable: isManualNotesEditable,
                        onTextChange: { notes in
                            guard isManualNotesEditable else { return }
                            saveManualNotes(meetingID: meeting.id, notes: notes)
                        }
                    )
                    .frame(maxWidth: MuesliTheme.pageMaxWidth, maxHeight: .infinity, alignment: .topLeading)
                    .background(MuesliTheme.backgroundBase)
                    .manualNotesEditorChrome(compact: usesCompactQuickNotes)
                }
                .padding(.horizontal, usesCompactQuickNotes ? rem(24) : rem(40))
                .padding(.top, usesCompactQuickNotes ? 0 : rem(12))
                .padding(.bottom, rem(24))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        } else if isEditingNotes {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                contentToolbar(for: meeting)

                TextEditor(text: $editableNotes)
                    .font(.system(size: rem(13), design: .monospaced))
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(MuesliTheme.spacing24)
                    .background(MuesliTheme.backgroundBase)
                    .frame(maxWidth: MuesliTheme.pageMaxWidth, maxHeight: .infinity, alignment: .topLeading)
                    .onChange(of: editableNotes) { _, _ in
                        debounceSaveNotes(for: meeting)
                    }
            }
            .frame(maxWidth: MuesliTheme.pageMaxWidth, alignment: .leading)
            .padding(.horizontal, MuesliTheme.pageInset)
            .padding(.top, rem(12))
            .padding(.bottom, rem(24))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else if isEditingTranscript {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                contentToolbar(for: meeting)

                TextEditor(text: $editableTranscript)
                    .font(MuesliTheme.reading())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(MuesliTheme.spacing24)
                    .background(MuesliTheme.backgroundBase)
                    .frame(maxWidth: MuesliTheme.pageMaxWidth, maxHeight: .infinity, alignment: .topLeading)
                    .onChange(of: editableTranscript) { _, _ in
                        debounceSaveTranscript(meetingID: meeting.id)
                    }
            }
            .frame(maxWidth: MuesliTheme.pageMaxWidth, alignment: .leading)
            .padding(.horizontal, MuesliTheme.pageInset)
            .padding(.top, rem(12))
            .padding(.bottom, rem(24))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            let sourceTarget = citationTarget(for: meeting)
            VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                contentToolbar(for: meeting)

                if meeting.source == .granolaImport, !meeting.manualNotes.isEmpty, !meeting.usesImportedManualNotes {
                    DisclosureGroup("Original manual notes from Granola") {
                        MeetingNotesView(markdown: meeting.manualNotes)
                            .frame(height: rem(200))
                    }
                }
                if meeting.source == .granolaImport, documentMode == .notes, meeting.formattedNotes.isEmpty {
                    Text("No summary was included in this export.")
                        .foregroundStyle(MuesliTheme.textSecondary)
                }
                if meeting.source == .granolaImport, documentMode == .transcript, meeting.rawTranscript.isEmpty {
                    Text("No transcript was included in this export.")
                        .foregroundStyle(MuesliTheme.textSecondary)
                }

                // Right after a meeting switch the models still hold the previous meeting until its read
                // lands, and a label menu on them would write that meeting's names.
                let shownNames = speakerNames?.meetingID == meeting.id ? speakerNames : nil
                if documentMode == .transcript, let shownNames {
                    MeetingSpeakerSuggestionChips(model: shownNames)
                    if let droppedSpeakerNames, droppedSpeakerNames.meetingID == meeting.id {
                        MeetingDroppedSpeakerNamesList(model: droppedSpeakerNames, speakerNames: shownNames)
                    }
                }
                let notesMarkdown = Self.notesDisplayContent(for: meeting, citation: sourceTarget?.citation, speakerNames: shownNames?.names ?? [:], showsMyNotes: showsMyNotes)
                // A cited passage owns the highlight; a search only tints the line it landed on.
                let citationRange = sourceTarget.flatMap { $0.showsTranscript || $0.citation.kind == .title ? nil : $0.locate(in: citationText(meeting, kind: $0.citation.kind)) }
                let _ = notesPaneProbe?(notesMarkdown)
                // A tick writes the stored notes, so it is offered only while the pane shows the
                // stored lines, no citation is narrowing the view to one passage, and the meeting
                // is no longer being captured.
                let togglesCheckbox = !isEditingNotes
                    && sourceTarget == nil
                    && (meeting.status == .completed || meeting.status == .noteOnly)
                let toggleCheckbox: ((Int) -> Void)? = togglesCheckbox ? { index in
                    // The shown and stored documents carry the same lines, so the clicked line
                    // index names the same line in storage.
                    let source = Self.notesSource(for: meeting, citation: nil, showsMyNotes: showsMyNotes)
                    let stored = Self.notesContent(for: meeting, citation: nil, showsMyNotes: showsMyNotes)
                    guard let updated = MeetingNotesCheckbox.toggled(stored, line: index) else { return }
                    Self.saveNotes(for: meeting, notes: updated, source: source, controller: controller)
                } : nil
                ZStack(alignment: .topLeading) {
                    MeetingNotesView(markdown: notesMarkdown,
                        highlightedRange: citationRange ?? searchHighlight,
                        footer: AnyView(RelatedMeetingsSection(meetingID: meeting.id, controller: controller)),
                        onToggleCheckbox: toggleCheckbox,
                        alignsToPageEdge: true)
                        .opacity(documentMode == .notes ? 1 : 0)
                        .allowsHitTesting(documentMode == .notes)
                        .accessibilityHidden(documentMode != .notes)

                    let _ = transcriptNamesProbe?(meeting.id, shownNames?.meetingID)
                    MeetingTranscriptView(transcript: meeting.rawTranscript, highlightedRange: sourceTarget.flatMap { $0.showsTranscript ? $0.locate(in: meeting.rawTranscript) : nil }, speakerNames: shownNames, presetFindQuery: searchFindQuery, findFocusRequest: transcriptFindFocus, playback: transcriptPlayback(for: meeting), meetingStart: MeetingBrowserLogic.parseDate(meeting.startTime))
                        .opacity(documentMode == .transcript ? 1 : 0)
                        .allowsHitTesting(documentMode == .transcript)
                        .accessibilityHidden(documentMode != .transcript)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            // A Raycast document: the full width of the page from a 28 point inset, so a wide
            // window never strands the notes in a narrow centered column.
            .padding(.horizontal, rem(28))
            .padding(.top, rem(2))
            .padding(.bottom, rem(24))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// A transcript line can only play a recording that is saved on disk, so the model is
    /// handed to the transcript on that condition alone.
    private func transcriptPlayback(for meeting: MeetingRecord) -> MeetingPlaybackModel? {
        guard !isInProgress,
              let path = meeting.savedRecordingPath?.trimmingCharacters(in: .whitespacesAndNewlines),
              !path.isEmpty,
              FileManager.default.fileExists(atPath: path)
        else { return nil }
        return playback
    }

    private func focusTranscriptFind() {
        guard let meeting, TranscriptFind.offersFind(status: meeting.status, transcript: meeting.rawTranscript) else { return }
        documentMode = .transcript
        transcriptFindFocus += 1
    }

    private var documentModePicker: some View {
        // Tinted and compact: a view option inside the dense meeting context toolbar.
        MuesliSegmentedSwitch(
            options: [MeetingDocumentMode.notes, .transcript],
            selection: $documentMode,
            accessibilityLabel: "",
            selectedKind: .tinted,
            size: .compact,
            title: { $0 == .notes ? "Notes" : "Transcript" }
        )
        .disabled(isEditingNotes || isEditingTranscript)
    }

    private func citationText(_ meeting: MeetingRecord, kind: MeetingChatSourceKind) -> String {
        switch kind { case .title: meeting.title; case .transcript: meeting.rawTranscript; case .manualNotes: meeting.manualNotes; case .generatedNotes: meeting.formattedNotes }
    }

    /// A search result opens the meeting on the text it matched. The request is spent
    /// once shown, so a later visit to the same meeting opens the way it always did.
    private func applySearchTarget(for meeting: MeetingRecord) {
        guard let target = appState.meetingSearchTarget, target.meetingID == meeting.id else { return }
        let shownNames = speakerNames?.meetingID == meeting.id ? speakerNames : nil
        let location = MeetingSearchTarget.locate(
            query: target.query,
            notes: Self.notesDisplayContent(for: meeting, citation: citationTarget(for: meeting)?.citation, speakerNames: shownNames?.names ?? [:], showsMyNotes: showsMyNotes),
            transcript: meeting.rawTranscript
        )
        switch location {
        case .notes(let range):
            searchHighlight = range
            searchFindQuery = nil
            documentMode = .notes
        case .transcript(let text):
            searchHighlight = nil
            searchFindQuery = text
            documentMode = .transcript
        case .none:
            searchHighlight = nil
            searchFindQuery = nil
        }
        appState.meetingSearchTarget = nil
    }

    private func citationTarget(for meeting: MeetingRecord) -> MeetingChatDocumentTarget? {
        guard let target = appState.meetingChatDocumentTarget, target.citation.meetingID == meeting.id else { return nil }
        return target
    }

    private var recordingModePicker: some View {
        HStack {
            MuesliSegmentedSwitch(
                options: [RecordingContentMode.notes, .live],
                selection: $recordingMode,
                accessibilityLabel: "",
                selectedKind: .tinted,
                size: .compact,
                title: { $0 == .notes ? "Notes" : "Live" }
            )
            Spacer()
        }
    }

    private func showsManualNotesEditor(for meeting: MeetingRecord) -> Bool {
        switch meeting.status {
        case .recording, .processing, .noteOnly, .failed:
            return true
        case .completed:
            return false
        }
    }

    private func canEditManualNotes(for meeting: MeetingRecord) -> Bool {
        meeting.status == .recording || meeting.status == .noteOnly || meeting.status == .failed
    }

    private func isPreparingThisMeeting(_ meeting: MeetingRecord) -> Bool {
        meeting.status == .recording
            && appState.isMeetingStarting
            && !appState.isMeetingRecording
    }

    @ViewBuilder
    private func compactHeaderActions(for meeting: MeetingRecord, appliedTemplate: MeetingTemplateSnapshot) -> some View {
        HStack(spacing: MuesliTheme.spacing8) {
            recordingRecoveryHeaderAction(for: meeting)
            resumeChooserIfAvailable(for: meeting)
            exportMenu(for: meeting)

            if isSummarizing {
                ProgressView()
                    .controlSize(MuesliTheme.controlSize(.small))
                    .help("Summarizing meeting")
            }

            if isEditingNotes || isEditingTranscript {
                editButton(for: meeting)
            } else {
                compactMoreActionsMenu(for: meeting, appliedTemplate: appliedTemplate)
            }
        }
    }

    private func beginSummary(for meeting: MeetingRecord, summaryConfig: AppConfig? = nil) {
        guard !isSummarizing else { return }
        regenerateUndo.capture(meetingID: meeting.id, notes: meeting.formattedNotes)
        isSummarizing = true
        let completion: (Result<Void, Error>) -> Void = { [meeting] result in
            isSummarizing = false
            switch result {
            case .success:
                if let updated = controller.meeting(id: meeting.id) {
                    syncLocalState(with: updated)
                }
            case .failure(let error):
                syncPendingTemplateSelectionIfNeeded(
                    for: controller.meeting(id: meeting.id) ?? meeting
                )
                summaryErrorMessage = error.localizedDescription
            }
        }
        if hasPendingTemplateChange(for: meeting) {
            controller.applyMeetingTemplate(id: pendingTemplateID, to: meeting, summaryConfig: summaryConfig, completion: completion)
        } else {
            controller.resummarize(meeting: meeting, summaryConfig: summaryConfig, completion: completion)
        }
    }

    @ViewBuilder
    private func editButton(for meeting: MeetingRecord) -> some View {
        iconButton(
            isEditingNotes || isEditingTranscript ? "checkmark.circle" : "pencil",
            label: editButtonLabel
        ) {
            toggleEditing(for: meeting)
        }
        .disabled(isRetranscribing && !isEditingNotes && !isEditingTranscript)
    }

    private func toggleEditing(for meeting: MeetingRecord) {
        if isEditingNotes {
            notesSaveTask?.cancel()
            notesSaveTask = nil
            Self.saveNotes(for: meeting, notes: editableNotes, citation: editingNotesCitation, source: editingNotesSource, controller: controller)
            isEditingNotes = false
            editingNotesCitation = nil
            editingNotesSource = nil
        } else if isEditingTranscript {
            guard !isRetranscribing else { return }
            transcriptSaveTask?.cancel()
            transcriptSaveTask = nil
            let shouldPromptForResummary = Self.shouldPromptForTranscriptResummary(
                hadStructuredNotes: transcriptEditHadStructuredNotes,
                originalTranscript: transcriptEditOriginalTranscript,
                editedTranscript: editableTranscript
            )
            controller.updateMeetingTranscript(id: meeting.id, transcript: editableTranscript)
            isEditingTranscript = false
            transcriptEditOriginalTranscript = nil
            transcriptEditHadStructuredNotes = false
            if shouldPromptForResummary {
                transcriptResummaryPromptMeetingID = meeting.id
            }
        } else if documentMode == .transcript {
            editableTranscript = meeting.rawTranscript
            transcriptEditOriginalTranscript = meeting.rawTranscript
            transcriptEditHadStructuredNotes = meeting.notesState == .structuredNotes
            isEditingTranscript = true
        } else {
            documentMode = .notes
            editingNotesCitation = citationTarget(for: meeting)?.citation
            editingNotesSource = Self.notesSource(for: meeting, citation: editingNotesCitation, showsMyNotes: showsMyNotes)
            editableNotes = Self.notesContent(for: meeting, citation: editingNotesCitation, showsMyNotes: showsMyNotes)
            isEditingNotes = true
        }
    }

    @ViewBuilder
    private func retranscribeAction(for meeting: MeetingRecord, accessibilityIdentifier: String) -> some View {
        if meeting.savedRecordingPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
           meeting.status != .recording, meeting.status != .noteOnly {
            Menu {
                let models = BackendOption.downloadedMeetingTranscription
                if models.isEmpty { Text("Download a meeting model in Settings") }
                ForEach(models, id: \.model) { model in
                    Button(model.label) {
                        pendingRetranscriptionBackend = model
                    }
                }
            } label: {
                Label("Re-transcribe", systemImage: "waveform")
            }
            .disabled(!controller.canRetranscribeMeeting(meeting) || isSummarizing || isEditingNotes || isEditingTranscript)
            .accessibilityIdentifier(accessibilityIdentifier)
        }
    }

    @ViewBuilder
    private func recordingRecoveryHeaderAction(for meeting: MeetingRecord) -> some View {
        retranscribeAction(for: meeting, accessibilityIdentifier: "meeting.retranscription.header.models")
            .featureTourTarget(.meetingRetranscription)
    }

    @ViewBuilder
    private func retranscriptionStatus(for meeting: MeetingRecord) -> some View {
        if appState.meetingRetranscriptions[meeting.id] != nil {
            VStack(alignment: .leading, spacing: rem(8)) {
                HStack {
                    if let job = appState.meetingRetranscriptions[meeting.id] {
                        if job.isRunning { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
                        Text(job.message).font(MuesliTheme.font(.callout))
                        Spacer()
                        if job.isRunning {
                            Button("Cancel") { controller.cancelMeetingRetranscription(id: meeting.id) }
                        } else {
                            Button("Dismiss") { appState.meetingRetranscriptions[meeting.id] = nil }
                        }
                    }
                }
                if let job = appState.meetingRetranscriptions[meeting.id], job.isRunning {
                    if job.phase == .transcribing || job.phase == .diarizing { ProgressView(value: job.fraction) }
                    if !job.preview.isEmpty {
                        Text(job.preview).font(MuesliTheme.font(.callout)).lineLimit(3).foregroundStyle(MuesliTheme.textSecondary)
                    }
                }
                if let warning = appState.meetingRetranscriptions[meeting.id]?.warning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(MuesliTheme.font(.callout))
                        .foregroundStyle(MuesliTheme.destructiveText)
                        .accessibilityIdentifier("meeting.retranscription.diarizationWarning")
                }
            }
            .padding(.horizontal, usesCompactQuickNotes ? rem(24) : rem(40))
            .padding(.bottom, rem(12))
            .accessibilityIdentifier("meeting.retranscription.status")
        }
    }

    static func showsRecordingRecoveryAction(for meeting: MeetingRecord) -> Bool {
        meeting.status == .failed && meeting.savedRecordingPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }

    private func recordingStatus(for meeting: MeetingRecord) -> some View {
        HStack(spacing: rem(6)) {
            Circle()
                .fill(appState.isMeetingRecordingPaused ? MuesliTheme.transcribing : MuesliTheme.recording)
                .frame(width: rem(7), height: rem(7))
            if appState.isMeetingRecordingPaused {
                Text("Paused")
            } else if let startedAt = controller.activeMeetingStartedAt {
                Text(startedAt, style: .timer).monospacedDigit()
            } else {
                Text("Recording")
            }
        }
        .font(MuesliTheme.font(size: 12))
        .foregroundStyle(MuesliTheme.textSecondary)
        .accessibilityLabel(appState.isMeetingRecordingPaused ? "Recording paused" : "Recording")
    }

    private func recordingContextRow(for meeting: MeetingRecord) -> some View {
        HStack(spacing: rem(16)) {
            recordingTemplatePicker(for: meeting)
            Button { showRecordingDetails.toggle() } label: {
                HStack(spacing: rem(6)) {
                    Text("Details")
                    Image(systemName: "chevron.down").font(.system(size: rem(9)))
                }
                .foregroundStyle(MuesliTheme.textSecondary)
                .padding(.horizontal, rem(6))
                .frame(minHeight: rem(28))
                .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .popover(isPresented: $showRecordingDetails) {
                VStack(alignment: .leading, spacing: rem(16)) {
                    folderPill(for: meeting)
                    MeetingParticipantsView(meetingID: meeting.id, controller: controller)
                    if meeting.status == .recording, controller.visualMemory.recordingMeetingID != meeting.id {
                        Divider()
                        Button {
                            showRecordingDetails = false
                            controller.startMeetingScreenRecording()
                        } label: {
                            Label("Record Screen…", systemImage: "record.circle")
                        }
                        .disabled(controller.visualMemory.isPreparing || controller.visualMemory.isFinalizing
                                  || appState.isMeetingRecordingPaused || isPreparingThisMeeting(meeting))
                    }
                }
                .padding(rem(20))
                .frame(width: rem(280))
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func recordingTemplatePicker(for meeting: MeetingRecord) -> some View {
        if meeting.status == .recording || meeting.status == .processing {
            let template = controller.meetingTemplateSnapshot(for: meeting)
            Menu {
                templateMenuItems(for: meeting, appliedTemplate: template)
            } label: {
                Text("Template: \(template.name)")
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .fixedSize(horizontal: false, vertical: true)
            .disabled(meeting.status != .recording || isPreparingThisMeeting(meeting))
            .accessibilityIdentifier("meeting.recording.template")
        }
    }

    private func selectTemplate(_ id: String, for meeting: MeetingRecord) {
        if meeting.status == .recording || meeting.status == .processing {
            do {
                try controller.selectRecordingTemplate(id: id, meetingID: meeting.id)
                pendingTemplateID = id
            } catch {
                summaryErrorMessage = error.localizedDescription
            }
        } else {
            pendingTemplateID = id
        }
    }

    @ViewBuilder
    private func templateMenuItems(for meeting: MeetingRecord, appliedTemplate: MeetingTemplateSnapshot) -> some View {
            Button {
                selectTemplate(MeetingTemplates.autoID, for: meeting)
            } label: {
                templateMenuItem(
                    title: MeetingTemplates.auto.title,
                    systemImage: MeetingTemplates.auto.icon,
                    isSelected: pendingTemplateID == MeetingTemplates.autoID
                )
            }

            Section("Built-in Templates") {
                ForEach(controller.builtInMeetingTemplates()) { template in
                    Button {
                        selectTemplate(template.id, for: meeting)
                    } label: {
                        templateMenuItem(
                            title: template.title,
                            systemImage: template.icon,
                            isSelected: pendingTemplateID == template.id
                        )
                    }
                }
            }

            if !controller.customMeetingTemplates().isEmpty {
                Section("Custom Templates") {
                    ForEach(controller.customMeetingTemplates()) { template in
                        Button {
                            selectTemplate(template.id, for: meeting)
                        } label: {
                            let resolved = MeetingTemplates.customDefinition(from: template)
                            templateMenuItem(
                                title: template.name,
                                systemImage: resolved.icon,
                                isSelected: pendingTemplateID == template.id
                            )
                        }
                    }
                }
            }

            Divider()

            Button("Manage Templates…") {
                controller.showMeetingTemplatesManager()
            }
    }

    /// The one row above the document that stays: the AI notes and My notes switch when the
    /// meeting has both, and Done while an edit is open. Copy, the template and Regenerate live
    /// in the bar and the action panel.
    @ViewBuilder
    private func contentToolbar(for meeting: MeetingRecord) -> some View {
        let offersSource = documentMode == .notes && Self.offersMyNotesSwitch(for: meeting)
        let isEditing = isEditingNotes || isEditingTranscript
        if offersSource || isEditing {
            HStack(spacing: MuesliTheme.spacing8) {
                if offersSource {
                    MuesliSegmentedSwitch(
                        options: [false, true],
                        selection: $showsMyNotes,
                        accessibilityLabel: "Notes shown",
                        selectedKind: .tinted,
                        size: .compact,
                        title: { $0 ? "My notes" : "AI notes" }
                    )
                    .disabled(isEditingNotes)
                    .accessibilityIdentifier("meeting.notes.sourceSwitch")
                }
                Spacer()
                if isEditing {
                    HStack(spacing: rem(6)) {
                        editButton(for: meeting)
                        MuesliShortcutHint(shortcut: MeetingDetailShortcuts.edit)
                    }
                }
            }
            .frame(maxWidth: MuesliTheme.pageMaxWidth, alignment: .leading)
        }
    }

    @ViewBuilder
    private func manualNotesToolbar(for meeting: MeetingRecord) -> some View {
        HStack(spacing: MuesliTheme.spacing8) {
            if canEditManualNotes(for: meeting) {
                Text(manualNotesSaveStatus.label)
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .foregroundStyle(MuesliTheme.textTertiary)
            }

            Spacer()

            markdownToolbarButton(systemImage: "textformat.size", label: "Heading") {
                manualEditorCommand = MarkdownEditorCommand(kind: .heading)
            }
            markdownToolbarButton(systemImage: "bold", label: "Bold") {
                manualEditorCommand = MarkdownEditorCommand(kind: .bold)
            }
            markdownToolbarButton(systemImage: "list.bullet", label: "Bullet") {
                manualEditorCommand = MarkdownEditorCommand(kind: .bullet)
            }
            markdownToolbarButton(systemImage: "checklist", label: "Checkbox") {
                manualEditorCommand = MarkdownEditorCommand(kind: .checkbox)
            }
        }
        .frame(maxWidth: MuesliTheme.pageMaxWidth, alignment: .leading)
    }

    @ViewBuilder
    private func statusChip(for meeting: MeetingRecord) -> some View {
        let isPreparing = isPreparingThisMeeting(meeting)
        let isPaused = meeting.status == .recording && appState.isMeetingRecordingPaused
        let label = isPreparing ? "Preparing" : isPaused ? "Paused" : meeting.status.displayLabel
        let color = isPreparing || isPaused ? MuesliTheme.transcribing : meeting.status.displayColor
        HStack(spacing: rem(6)) {
            Circle()
                .fill(color)
                .frame(width: rem(7), height: rem(7))
            Text(label)
                .font(MuesliTheme.font(size: 11, weight: .medium))
                .foregroundStyle(MuesliTheme.textSecondary)
        }
        .padding(.horizontal, MuesliTheme.spacing8)
        .padding(.vertical, rem(6))
        .background(MuesliTheme.surfacePrimary)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func recordingControlGroup(for meeting: MeetingRecord) -> some View {
        if meeting.status == .recording {
            if isPreparingThisMeeting(meeting) {
                meetingPreparationControlGroup(for: meeting)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: MuesliTheme.spacing8) {
                        recordingStatus(for: meeting)
                        markMomentButton(for: meeting)
                        pauseResumeRecordingButton
                        stopRecordingButton
                        discardRecordingButton
                    }

                    VStack(alignment: .trailing, spacing: MuesliTheme.spacing8) {
                        recordingStatus(for: meeting)
                        HStack(spacing: MuesliTheme.spacing8) {
                            markMomentButton(for: meeting)
                            pauseResumeRecordingButton
                            stopRecordingButton
                            discardRecordingButton
                        }
                    }
                }
            }
        } else if controller.canDeleteMeeting(meeting), meeting.status == .noteOnly || meeting.status == .failed {
            HStack(spacing: MuesliTheme.spacing8) {
                statusChip(for: meeting)
                deleteButton
            }
        } else {
            statusChip(for: meeting)
        }
    }

    /// The resume control only makes sense on a finished meeting when no other
    /// recording/editing workflow is active.
    @ViewBuilder
    private func resumeChooserIfAvailable(for meeting: MeetingRecord) -> some View {
        if controller.canResumeFinishedMeeting(meeting),
           !appState.isMeetingRecording,
           !appState.isMeetingStarting,
           !isEditingNotes,
           !isEditingTranscript,
           !isSummarizing,
           !isRetranscribing {
            resumeRecordingButton(for: meeting)
        }
    }

    @ViewBuilder
    private func meetingPreparationControlGroup(for meeting: MeetingRecord) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: MuesliTheme.spacing8) {
                statusChip(for: meeting)
                meetingPreparationStatus
                cancelMeetingPreparationButton
            }
            .recordingControlsBackground()

            VStack(alignment: .trailing, spacing: MuesliTheme.spacing8) {
                statusChip(for: meeting)
                HStack(spacing: MuesliTheme.spacing8) {
                    meetingPreparationStatus
                    cancelMeetingPreparationButton
                }
                .recordingControlsBackground()
            }
        }
    }

    @ViewBuilder
    private func markdownToolbarButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: rem(13), weight: .semibold))
                .frame(width: rem(28), height: rem(28))
        }
        .buttonStyle(.muesli(.quiet))
        .help(label)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func exportMenu(for meeting: MeetingRecord) -> some View {
        let currentContent: MeetingExportContent = documentMode == .transcript ? .transcript : .notes
        let currentLabel = documentMode == .transcript ? "Export Transcript" : "Export Notes"
        Menu {
            Button {
                MeetingExporter.export(meeting: meeting, content: currentContent,
                    notesOverride: Self.notesExportOverride(for: meeting, citation: citationTarget(for: meeting)?.citation, showsMyNotes: showsMyNotes),
                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id))
            } label: {
                Label(currentLabel, systemImage: documentMode == .transcript ? "text.quote" : "doc.text")
            }
            Button {
                MeetingExporter.export(meeting: meeting, content: .fullMeeting,
                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id))
            } label: {
                Label("Export Full Meeting", systemImage: "doc.on.doc")
            }
        } label: {
            HStack(spacing: rem(6)) {
                MuesliTheme.menuLabelSymbol("square.and.arrow.up")
                    .font(.system(size: rem(10), weight: .semibold))
                Text("Export")
                    .font(MuesliTheme.font(size: 12, weight: .semibold))
            }
            .foregroundStyle(MuesliTheme.accentText)
            .padding(.horizontal, MuesliTheme.spacing12)
            .frame(minHeight: rem(28))
            .background(
                MuesliTheme.accentSubtle,
                in: RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(isEditingNotes || isEditingTranscript)
    }

    private func compactMoreActionsMenu(
        for meeting: MeetingRecord,
        appliedTemplate: MeetingTemplateSnapshot
    ) -> some View {
        Menu {
            Menu {
                templateMenuItems(for: meeting, appliedTemplate: appliedTemplate)
            } label: {
                Label(
                    "Template: \(labelForSelection(on: meeting, appliedTemplate: appliedTemplate))",
                    systemImage: iconName(forSelectionOn: meeting, appliedTemplate: appliedTemplate)
                )
            }
            .disabled(meeting.status == .processing || isSummarizing)

            Menu {
                if controller.canUseSummaryProvider(appState.selectedMeetingSummaryBackend) {
                    Button("Use Settings (\(appState.selectedMeetingSummaryBackend.label))") {
                        beginSummary(for: meeting)
                    }
                } else {
                    Button("Configure \(appState.selectedMeetingSummaryBackend.label) in Settings…") {
                        controller.openHistoryWindow(tab: .settings)
                    }
                }
                Divider()
                ForEach(MeetingSummaryBackendOption.all, id: \.backend) { provider in
                    if controller.canUseSummaryProvider(provider) {
                        Menu(provider.label) {
                            ForEach(provider.summaryModels(config: appState.config,
                                openRouterModels: appState.openRouterSummaryModels
                            ), id: \.id) { model in
                                Button(model.label) {
                                    beginSummary(for: meeting, summaryConfig: provider.summaryConfiguration(from: appState.config, model: model.id))
                                }
                            }
                            if provider == .openRouter {
                                if case .failed = appState.openRouterSummaryCatalogState {
                                    Divider()
                                    Button("Retry Loading Models") {
                                        controller.loadOpenRouterModels(.text, force: true)
                                    }
                                } else if appState.openRouterSummaryCatalogState == .loading {
                                    Text("Loading models…")
                                }
                            }
                        }
                    }
                }
            } label: {
                Label(primarySummaryActionLabel(for: meeting), systemImage: "sparkles")
            }
            .disabled(isSummarizing || isRetranscribing)

            retranscribeAction(for: meeting, accessibilityIdentifier: "meeting.retranscription.menu.models")

            Button {
                toggleEditing(for: meeting)
            } label: {
                Label(editButtonLabel, systemImage: "pencil")
            }
            .disabled(isRetranscribing)

            if meeting.savedRecordingPath != nil || controller.canDeleteMeeting(meeting) {
                Divider()

                if let savedRecordingPath = meeting.savedRecordingPath {
                    Button {
                        controller.revealMeetingRecordingInFinder(path: savedRecordingPath)
                    } label: {
                        Label("Show Recording", systemImage: "folder")
                    }
                }

                if controller.canDeleteMeeting(meeting) {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete Meeting", systemImage: "trash")
                    }
                }
            }
        } label: {
            MuesliTheme.menuLabelSymbol("ellipsis")
                .font(.system(size: rem(12), weight: .semibold))
                .foregroundStyle(MuesliTheme.textSecondary)
                .frame(width: rem(30), height: rem(28))
                .background(MuesliTheme.surfacePrimary)
                .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                .overlay(
                    RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                        .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("More actions")
    }

    private func templateMenuItem(title: String, systemImage: String, isSelected: Bool) -> some View {
        HStack(spacing: rem(8)) {
            Image(systemName: isSelected ? "checkmark" : systemImage)
                .frame(width: rem(12))
            Text(title)
        }
    }

    @ViewBuilder
    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: rem(4)) {
                Image(systemName: systemImage)
                    .font(.system(size: rem(11)))
                Text(label)
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(minHeight: rem(28))
        }
        .buttonStyle(.muesli(.secondary))
    }

    private var deleteButton: some View {
        iconButton("trash", label: "Delete") {
            showDeleteConfirmation = true
        }
    }

    private var meetingPreparationStatus: some View {
        HStack(spacing: rem(6)) {
            ProgressView()
                .controlSize(MuesliTheme.controlSize(.small))
                .frame(width: rem(14), height: rem(14))
                .accessibilityLabel("Preparing transcription")
            Text(appState.meetingStartStatus ?? "Meeting transcription will start shortly.")
                .font(MuesliTheme.font(size: 12, weight: .semibold))
                .foregroundStyle(MuesliTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, MuesliTheme.spacing12)
        .padding(.vertical, rem(6))
        .background(MuesliTheme.surfacePrimary)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    private var cancelMeetingPreparationButton: some View {
        iconButton("xmark", label: "Cancel") {
            controller.cancelMeetingPreparation()
        }
        .help("Cancel meeting preparation")
    }

    /// Marks the current moment in the notes with the clock time. Shown only while
    /// the notes editor accepts typing so the caret always has somewhere to land.
    @ViewBuilder
    private func markMomentButton(for meeting: MeetingRecord) -> some View {
        if canEditManualNotes(for: meeting) {
            Button {
                manualEditorCommand = MarkdownEditorCommand(kind: .mark)
                recordingMode = .notes
            } label: {
                Label("Mark", systemImage: "bookmark")
                    .font(MuesliTheme.font(size: 12, weight: .semibold))
                    .padding(.horizontal, MuesliTheme.spacing12)
                    .frame(minHeight: rem(28))
            }
            .buttonStyle(.muesli(.secondary))
            .keyboardShortcut("m", modifiers: [.command, .shift])
            .accessibilityIdentifier("meeting.recording.mark")
            .help("Add a notes line with the current time (Command-Shift-M)")
        }
    }

    private var pauseResumeRecordingButton: some View {
        let isPaused = appState.isMeetingRecordingPaused
        return RecordingPauseButton(isPaused: isPaused) {
            controller.toggleMeetingRecordingPause()
        }
        .disabled(!appState.isMeetingRecording)
        .help(isPaused ? "Resume recording" : "Pause recording")
    }

    /// Shown on a finished meeting when no recording is active. A split control:
    /// the left segment resumes recording into this meeting artifact; the right
    /// chevron opens a menu that also offers starting a linked follow-up meeting.
    /// (Not `Menu(primaryAction:)` — with a plain custom label on macOS the
    /// chevron segment doesn't render, leaving the menu unreachable.)
    @ViewBuilder
    private func resumeRecordingButton(for meeting: MeetingRecord) -> some View {
        HStack(spacing: 1) {
            Button {
                controller.resumeFinishedMeeting(meetingID: meeting.id)
            } label: {
                HStack(spacing: rem(6)) {
                    Image(systemName: "record.circle")
                        .font(.system(size: rem(10), weight: .semibold))
                    Text("Resume")
                        .font(MuesliTheme.font(size: 12, weight: .semibold))
                }
                .padding(.horizontal, MuesliTheme.spacing12)
                .frame(minHeight: rem(28))
            }
            .buttonStyle(.muesli(.primary))
            .help("Resume recording")

            Menu {
                Button {
                    controller.resumeFinishedMeeting(meetingID: meeting.id)
                } label: {
                    Label("Resume recording", systemImage: "record.circle")
                }
                Button {
                    controller.startFollowUpMeeting(fromMeetingID: meeting.id)
                } label: {
                    Label("Start a follow-up", systemImage: "arrow.turn.down.right")
                }
            } label: {
                MuesliTheme.menuLabelSymbol("chevron.down")
                    .font(.system(size: rem(9), weight: .semibold))
                    .foregroundStyle(MuesliTheme.onAccent)
                    .padding(.horizontal, rem(8))
                    .frame(maxHeight: .infinity)
                    .background(MuesliTheme.accent)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize(horizontal: true, vertical: false)
            .help("Resume recording, or start a follow-up meeting")
            .accessibilityLabel("More resume options")
        }
        .fixedSize()
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                .strokeBorder(MuesliTheme.accent.opacity(MuesliTheme.opacityMedium), lineWidth: 1)
        )
    }

    private var stopRecordingButton: some View {
        Button {
            if let meeting {
                flushTitleSave(meetingID: meeting.id)
            }
            controller.stopMeetingRecording()
        } label: {
            RecordingControlLabel(title: "Stop", systemImage: "stop.fill")
        }
        .buttonStyle(.muesli(.recording))
        .disabled(!appState.isMeetingRecording)
        .help("Stop recording")
    }

    private var discardRecordingButton: some View {
        Button { controller.discardMeetingWithConfirmation() } label: {
            Image(systemName: "xmark")
                .font(.system(size: rem(13), weight: .medium))
                .foregroundStyle(MuesliTheme.textSecondary)
                .frame(width: rem(32), height: rem(32))
                .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .help("Discard recording")
        .accessibilityLabel("Discard recording")
        .disabled(!appState.isMeetingRecording)
    }

    /// Breadcrumb strip shown when this meeting is part of a follow-up thread:
    /// a link to the direct predecessor, total thread size, and direct follow-ups
    /// in chronological order. Root meetings show no predecessor link.
    @ViewBuilder
    private var threadBreadcrumb: some View {
        if let threadContext {
            VStack(alignment: .leading, spacing: rem(4)) {
                if let predecessor = threadContext.predecessor {
                    threadLink(
                        icon: "arrow.turn.left.up",
                        text: "Follow-up to: \(predecessor.title) \u{00B7} \(MeetingBrowserLogic.formatStartTime(predecessor.startTime))",
                        targetID: predecessor.id
                    )
                }
                Text("Thread \u{00B7} \(threadContext.count) meetings")
                    .font(MuesliTheme.font(size: 11, weight: .medium))
                    .foregroundStyle(MuesliTheme.textTertiary)
                switch threadContext.successors.count {
                case 0:
                    EmptyView()
                case 1:
                    if let successor = threadContext.successors.first {
                        threadLink(
                            icon: "arrow.turn.left.down",
                            text: "Followed by: \(successor.title) \u{00B7} \(MeetingBrowserLogic.formatStartTime(successor.startTime))",
                            targetID: successor.id
                        )
                    }
                default:
                    VStack(alignment: .leading, spacing: rem(4)) {
                        Text("Follow-ups (\(threadContext.successors.count))")
                            .font(MuesliTheme.font(size: 11, weight: .medium))
                            .foregroundStyle(MuesliTheme.textTertiary)
                        ForEach(threadContext.successors) { successor in
                            threadLink(
                                icon: "arrow.turn.left.down",
                                text: "\(successor.title) \u{00B7} \(MeetingBrowserLogic.formatStartTime(successor.startTime))",
                                targetID: successor.id
                            )
                        }
                    }
                }
            }
        }
    }

    private func threadLink(icon: String, text: String, targetID: Int64) -> some View {
        Button {
            if appState.meetingDetailReturnDestination == .timeline {
                controller.showTimelineMeetingDocument(id: targetID)
            } else {
                controller.showMeetingDocument(id: targetID)
            }
        } label: {
            // Stacked links sit 3pt apart, so only close the icon/text gap rather than grow them.
            HStack(spacing: rem(4)) {
                Image(systemName: icon)
                    .font(.system(size: rem(9), weight: .semibold))
                Text(text)
                    .font(MuesliTheme.font(size: 11, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(MuesliTheme.accentText)
            .frame(minHeight: rem(28))
            .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .help("Open this meeting")
    }

    @ViewBuilder
    private func folderPill(for meeting: MeetingRecord) -> some View {
        let currentFolder = meeting.folderID.flatMap { fid in
            appState.folders.first(where: { $0.id == fid })
        }
        let hasFolder = currentFolder != nil
        Button {
            showFolderPopover.toggle()
        } label: {
            HStack(spacing: rem(6)) {
                Image(systemName: hasFolder ? "folder.fill" : "folder.badge.plus")
                    .font(.system(size: rem(10)))
                Text(currentFolder?.name ?? "Add to folder")
                    .font(MuesliTheme.font(size: 11, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(height: MeetingHeaderLayout.contextControlHeight)
        }
        .buttonStyle(.muesli(hasFolder ? .tinted : .secondary))
        .help(hasFolder ? "Change folder" : "Add to folder")
        .popover(isPresented: $showFolderPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                if !appState.folders.isEmpty {
                    ForEach(appState.folders) { folder in
                        let isActive = meeting.folderID == folder.id
                        folderPopoverRow(icon: "folder", label: folder.name, isActive: isActive) {
                            controller.moveMeeting(id: meeting.id, toFolder: isActive ? nil : folder.id)
                            showFolderPopover = false
                        }
                    }
                    Divider().padding(.vertical, rem(4))
                }
                folderPopoverRow(icon: "folder.badge.plus", label: "New Folder...") {
                    showFolderPopover = false
                    newFolderName = ""
                    showNewFolderPrompt = true
                }
            }
            .padding(rem(8))
            .frame(minWidth: rem(200))
        }
        .alert("New Folder", isPresented: $showNewFolderPrompt) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                let trimmed = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                controller.createFolderAndMoveMeeting(name: trimmed, meetingID: meeting.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Create a new folder and move this meeting into it.")
        }
    }

    @ViewBuilder
    private func folderPopoverRow(icon: String, label: String, isActive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: rem(8)) {
                Image(systemName: icon)
                    .font(.system(size: rem(11)))
                    .frame(width: rem(16))
                Text(label)
                    .font(MuesliTheme.callout())
                Spacer()
                if isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: rem(10), weight: .semibold))
                        .foregroundStyle(MuesliTheme.accentText)
                }
            }
            .padding(.horizontal, rem(8))
            .padding(.vertical, rem(6))
        }
        .buttonStyle(.muesli(.quiet))
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private var transcriptCTA: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            if hasApiKey {
                Image(systemName: "sparkles")
                    .foregroundStyle(MuesliTheme.accentText)
                Text("Use \(primarySummaryActionLabel) to turn this raw transcript into AI meeting notes and a cleaned-up title.")
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
            } else {
                Image(systemName: "key.fill")
                    .foregroundStyle(MuesliTheme.accentText)
                Text("Configure \(appState.selectedMeetingSummaryBackend.label) in Settings to generate meeting notes")
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                Spacer()
                MuesliTextButton("Open Settings", font: MuesliTheme.font(size: 12, weight: .medium), color: MuesliTheme.accentText) {
                    controller.openHistoryWindow(tab: .settings)
                }
            }
        }
        .padding(MuesliTheme.spacing12)
        .background(MuesliTheme.accentSubtle)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
    }

    @ViewBuilder
    private func activeMeetingAudioWarningBanner(for meeting: MeetingRecord) -> some View {
        if meeting.status == .recording,
           let warning = appState.activeMeetingAudioWarning,
           warning.meetingID == meeting.id {
            HStack(alignment: .top, spacing: MuesliTheme.spacing8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: rem(13), weight: .semibold))
                    .foregroundStyle(MuesliTheme.warningText)
                Text(warning.message)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textPrimary)
                Spacer(minLength: MuesliTheme.spacing8)
            }
            .padding(MuesliTheme.spacing12)
            .background(MuesliTheme.transcribing.opacity(MuesliTheme.opacitySubtle))
            .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
            .overlay(
                RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                    .strokeBorder(MuesliTheme.transcribing.opacity(MuesliTheme.opacityMedium), lineWidth: 1)
            )
        }
    }

    private var hasApiKey: Bool {
        controller.canUseSummaryProvider(appState.selectedMeetingSummaryBackend)
    }

    private var primarySummaryActionLabel: String {
        guard let meeting else { return "Re-summarize" }
        return primarySummaryActionLabel(for: meeting)
    }

    private var copyButtonLabel: String {
        "Copy"
    }

    private var editButtonLabel: String {
        if isEditingNotes || isEditingTranscript {
            return "Done"
        }
        return documentMode == .transcript ? "Edit Transcript" : "Edit Notes"
    }

    private func primarySummaryActionLabel(for meeting: MeetingRecord) -> String {
        hasPendingTemplateChange(for: meeting) ? "Apply Template" : "Re-summarize"
    }

    private func activeCopyText(for meeting: MeetingRecord) -> String {
        switch documentMode {
        case .notes:
            return Self.copyContent(for: meeting, content: .notes,
                                    editedText: isEditingNotes ? editableNotes : nil,
                                    citation: isEditingNotes ? editingNotesCitation : citationTarget(for: meeting)?.citation,
                                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id),
                                    showsMyNotes: showsMyNotes)
        case .transcript:
            return Self.copyContent(for: meeting, content: .transcript,
                                    editedText: isEditingTranscript ? editableTranscript : nil,
                                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id))
        }
    }

    /// Composes exactly the body selected by Copy, including unsaved edits.
    static func copyContent(
        for meeting: MeetingRecord,
        content: MeetingDocumentMode,
        editedText: String? = nil,
        citation: MeetingChatCitation? = nil,
        speakerNames: [String: String] = [:],
        showsMyNotes: Bool = false
    ) -> String {
        var body: String
        switch content {
        case .notes:
            body = editedText ?? notesCopyContent(for: meeting, citation: citation, speakerNames: speakerNames, showsMyNotes: showsMyNotes)
            // The raw-notes editor includes a display-only title. Remove only
            // that exact leading heading before adding the metadata title.
            if editedText != nil, !usesManualNotes(for: meeting, citation: citation, showsMyNotes: showsMyNotes),
               meeting.notesState != .structuredNotes {
                let title = "# \(meeting.title)"
                if body == title {
                    body = ""
                } else {
                    for newline in ["\r\n", "\n"] {
                        let prefix = title + newline
                        if body.hasPrefix(prefix) {
                            body = String(body.dropFirst(prefix.count))
                            break
                        }
                    }
                }
            }
        case .transcript:
            body = editedText ?? SpeakerNameLayer.resolve(transcript: meeting.rawTranscript, names: speakerNames)
        }
        let wordCount = body.split(whereSeparator: { $0.isWhitespace }).count
        return MeetingExporter.metadataHeader(for: meeting, wordCount: wordCount) + "\n" + body
    }

    private func isRawTranscript(_ meeting: MeetingRecord) -> Bool {
        meeting.source != .granolaImport && meeting.notesState != .structuredNotes
    }

    private func hasPendingTemplateChange(for meeting: MeetingRecord) -> Bool {
        resolvedPendingTemplateDefinition(for: meeting).id != controller.meetingTemplateSnapshot(for: meeting).id
    }

    private func labelForSelection(on meeting: MeetingRecord, appliedTemplate: MeetingTemplateSnapshot) -> String {
        if pendingTemplateID == appliedTemplate.id {
            return appliedTemplate.name
        }
        return resolvedPendingTemplateDefinition(for: meeting).title
    }

    private func iconName(forSelectionOn meeting: MeetingRecord, appliedTemplate: MeetingTemplateSnapshot) -> String {
        if pendingTemplateID == appliedTemplate.id {
            return iconName(for: appliedTemplate)
        }
        return resolvedPendingTemplateDefinition(for: meeting).icon
    }

    private func iconName(for snapshot: MeetingTemplateSnapshot) -> String {
        switch snapshot.kind {
        case .auto:
            return MeetingTemplates.auto.icon
        case .builtin, .custom:
            return MeetingTemplates.resolveDefinition(
                id: snapshot.id,
                customTemplates: appState.config.customMeetingTemplates
            ).icon
        }
    }

    static func notesContent(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation? = nil,
        showsMyNotes: Bool = false
    ) -> String {
        notesContent(for: meeting, citation: citation, transcript: meeting.rawTranscript, showsMyNotes: showsMyNotes)
    }

    /// The Notes pane and Copy show applied names in the raw transcript fallback. The editor keeps the stored text,
    /// so a saved edit never writes a name into storage.
    static func notesDisplayContent(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation? = nil,
        speakerNames: [String: String],
        showsMyNotes: Bool = false
    ) -> String {
        notesContent(
            for: meeting,
            citation: citation,
            transcript: SpeakerNameLayer.resolve(transcript: meeting.rawTranscript, names: speakerNames),
            showsMyNotes: showsMyNotes
        )
    }

    private static func notesContent(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation?,
        transcript: String,
        showsMyNotes: Bool = false
    ) -> String {
        if usesManualNotes(for: meeting, citation: citation, showsMyNotes: showsMyNotes) {
            return meeting.manualNotes
        }
        if meeting.source == .granolaImport { return meeting.formattedNotes }
        if meeting.notesState != .structuredNotes {
            return "# \(meeting.title)\n\n## Raw Transcript\n\n\(transcript)"
        }
        return meeting.formattedNotes
    }

    static func saveNotes(
        for meeting: MeetingRecord,
        notes: String,
        citation: MeetingChatCitation? = nil,
        source: MeetingNotesSource? = nil,
        controller: MuesliController
    ) {
        if (source ?? notesSource(for: meeting, citation: citation)) == .manual {
            controller.updateMeetingManualNotes(id: meeting.id, notes: notes)
        } else {
            controller.updateMeetingNotes(id: meeting.id, notes: notes)
        }
    }

    /// Capture this on entering the editor; autosave can change the fallback predicate.
    static func notesSource(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation? = nil,
        showsMyNotes: Bool = false
    ) -> MeetingNotesSource {
        usesManualNotes(for: meeting, citation: citation, showsMyNotes: showsMyNotes) ? .manual : .summary
    }

    /// A completed meeting keeps two readings of its notes: what the operator typed while it
    /// ran and the summary written from it, so the view can offer the choice between them.
    static func offersMyNotesSwitch(for meeting: MeetingRecord) -> Bool {
        meeting.status == .completed
            && meeting.source == .meeting
            && !meeting.manualNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !meeting.formattedNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func usesManualNotes(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation?,
        showsMyNotes: Bool = false
    ) -> Bool {
        if showsMyNotes, offersMyNotesSwitch(for: meeting) { return true }
        return meeting.status == .noteOnly || meeting.usesImportedManualNotes
            || (citation?.meetingID == meeting.id && citation?.kind == .manualNotes)
    }

    /// The notes action exports the same source the detail view displays. Other
    /// export modes retain their normal transcript/full-meeting composition.
    static func notesExportOverride(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation? = nil,
        showsMyNotes: Bool = false
    ) -> String? {
        if usesManualNotes(for: meeting, citation: citation, showsMyNotes: showsMyNotes) { return meeting.manualNotes }
        return meeting.source == .granolaImport ? meeting.formattedNotes : nil
    }

    static func notesCopyContent(
        for meeting: MeetingRecord,
        citation: MeetingChatCitation? = nil,
        speakerNames: [String: String] = [:],
        showsMyNotes: Bool = false
    ) -> String {
        if usesManualNotes(for: meeting, citation: citation, showsMyNotes: showsMyNotes) {
            return meeting.manualNotes
        }
        if meeting.source == .granolaImport { return meeting.formattedNotes }
        if meeting.notesState != .structuredNotes {
            return "## Raw Transcript\n\n\(SpeakerNameLayer.resolve(transcript: meeting.rawTranscript, names: speakerNames))"
        }
        return meeting.formattedNotes
    }

    static func defaultDocumentMode(for meeting: MeetingRecord) -> MeetingDocumentMode {
        if meeting.status == .noteOnly || meeting.status == .recording || meeting.status == .processing || meeting.status == .failed {
            return .notes
        }
        if meeting.source == .granolaImport {
            return !meeting.manualNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !meeting.formattedNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? .notes : .transcript
        }
        return meeting.notesState == .structuredNotes
            ? MeetingDocumentMode.notes
            : MeetingDocumentMode.transcript
    }

    private func debounceSaveTitle(meetingID: Int64) {
        titleSaveTask?.cancel()
        let title = editableTitle
        let c = controller
        c.cacheMeetingTitle(id: meetingID, title: title)
        let item = DispatchWorkItem { c.updateMeetingTitle(id: meetingID, title: title) }
        titleSaveTask = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
    }

    private func flushTitleSave(meetingID: Int64) {
        titleSaveTask?.cancel()
        titleSaveTask = nil
        controller.updateMeetingTitle(id: meetingID, title: editableTitle)
    }

    private func debounceSaveNotes(for meeting: MeetingRecord) {
        notesSaveTask?.cancel()
        let notes = editableNotes
        let citation = editingNotesCitation
        let source = editingNotesSource
        let c = controller
        let item = DispatchWorkItem { Self.saveNotes(for: meeting, notes: notes, citation: citation, source: source, controller: c) }
        notesSaveTask = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
    }

    private func debounceSaveTranscript(meetingID: Int64) {
        transcriptSaveTask?.cancel()
        let transcript = editableTranscript
        let c = controller
        let item = DispatchWorkItem { c.updateMeetingTranscript(id: meetingID, transcript: transcript) }
        transcriptSaveTask = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
    }

    private func saveManualNotes(meetingID: Int64, notes: String) {
        manualNotesSaveStatus = .saving
        controller.cacheMeetingManualNotes(id: meetingID, notes: notes)
        scheduleManualNotesSaveStatusCheck(meetingID: meetingID, notes: notes)
    }

    private func scheduleManualNotesSaveStatusCheck(meetingID: Int64, notes: String) {
        manualNotesSaveStatusTask?.cancel()
        let item = DispatchWorkItem {
            guard loadedMeetingID == meetingID else { return }
            guard editableManualNotes == notes else { return }
            if controller.hasPersistedMeetingManualNotes(id: meetingID, notes: notes) {
                manualNotesSaveStatus = .saved
            }
        }
        manualNotesSaveStatusTask = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: item)
    }

    private var summaryErrorBinding: Binding<Bool> {
        Binding(
            get: { summaryErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    summaryErrorMessage = nil
                }
            }
        )
    }

    private var retranscriptionErrorBinding: Binding<Bool> {
        Binding(
            get: { retranscriptionErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    retranscriptionErrorMessage = nil
                }
            }
        )
    }

    private var transcriptResummaryPromptBinding: Binding<Bool> {
        Binding(
            get: { transcriptResummaryPromptMeetingID != nil },
            set: { isPresented in
                if !isPresented {
                    transcriptResummaryPromptMeetingID = nil
                }
            }
        )
    }

    private static func shouldPromptForTranscriptResummary(
        hadStructuredNotes: Bool,
        originalTranscript: String?,
        editedTranscript: String
    ) -> Bool {
        guard hadStructuredNotes, let originalTranscript else { return false }
        return originalTranscript != editedTranscript
    }

    private func resummarizeAfterTranscriptEdit() {
        guard let meetingID = transcriptResummaryPromptMeetingID else { return }
        transcriptResummaryPromptMeetingID = nil
        guard let updatedMeeting = controller.meeting(id: meetingID) else { return }
        isSummarizing = true
        controller.resummarize(meeting: updatedMeeting) { [meetingID] result in
            isSummarizing = false
            switch result {
            case .success:
                if let refreshed = controller.meeting(id: meetingID) {
                    syncLocalState(with: refreshed)
                }
            case .failure(let error):
                summaryErrorMessage = error.localizedDescription
            }
        }
    }

    private func resolvedPendingTemplateDefinition(for meeting: MeetingRecord) -> MeetingTemplateDefinition {
        if let resolved = MeetingTemplates.resolveExactDefinition(
            id: pendingTemplateID,
            customTemplates: appState.config.customMeetingTemplates
        ) {
            return resolved
        }
        return MeetingTemplates.resolveDefinition(
            id: controller.meetingTemplateSnapshot(for: meeting).id,
            customTemplates: appState.config.customMeetingTemplates
        )
    }

    private func syncPendingTemplateSelectionIfNeeded(for meeting: MeetingRecord?) {
        guard let meeting else { return }
        guard MeetingTemplates.resolveExactDefinition(
            id: pendingTemplateID,
            customTemplates: appState.config.customMeetingTemplates
        ) == nil else {
            return
        }
        pendingTemplateID = controller.meetingTemplateSnapshot(for: meeting).id
    }

    // Reads both speaker name models again after a name or a person changes. Nothing here writes.
    private func reloadSpeakerNames(for meetingID: Int64) async {
        if let speakerNames, speakerNames.meetingID == meetingID {
            await speakerNames.reload()
        }
        if let droppedSpeakerNames, droppedSpeakerNames.meetingID == meetingID {
            await droppedSpeakerNames.reload()
        }
    }

    private func syncLocalState(with meeting: MeetingRecord?) {
        let previousMeetingID = loadedMeetingID
        let meetingChanged = previousMeetingID != meeting?.id
        loadedMeetingID = meeting?.id
        threadContext = meeting.flatMap { controller.meetingThreadContext(for: $0.id) }
        editableTitle = meeting?.title ?? ""
        if meetingChanged || !isEditingNotes {
            editableNotes = meeting.map { Self.notesContent(for: $0, citation: citationTarget(for: $0)?.citation, showsMyNotes: showsMyNotes) } ?? ""
        }
        if meetingChanged || !isEditingTranscript {
            editableTranscript = meeting?.rawTranscript ?? ""
        }
        if meetingChanged {
            regenerateUndo.clear()
            editableManualNotes = meeting?.manualNotes ?? ""
            manualNotesSaveStatus = .saved
            transcriptResummaryPromptMeetingID = nil
            transcriptEditOriginalTranscript = nil
            transcriptEditHadStructuredNotes = false
        } else {
            syncManualNotesState(with: meeting)
        }
        pendingTemplateID = meeting.map { controller.meetingTemplateSnapshot(for: $0).id } ?? controller.defaultMeetingTemplate().id
        if meetingChanged {
            hasNotesSelection = false
            showsMyNotes = false
            showRecordingDetails = false
            documentMode = meeting.map(Self.defaultDocumentMode(for:)) ?? .notes
            isEditingNotes = false
            editingNotesCitation = nil
            editingNotesSource = nil
            isEditingTranscript = false
            showFolderPopover = false
            showNewFolderPrompt = false
            newFolderName = ""
        }
    }

    private func syncManualNotesState(with meeting: MeetingRecord?) {
        let persistedManualNotes = meeting?.manualNotes ?? ""
        if manualNotesSaveStatus == .saving, editableManualNotes != persistedManualNotes {
            return
        }
        editableManualNotes = persistedManualNotes
        manualNotesSaveStatus = .saved
    }

    private func formatDuration(_ seconds: Double) -> String {
        let rounded = Int(seconds.rounded())
        if rounded >= 3600 {
            return "\(rounded / 3600)h \((rounded % 3600) / 60)m"
        }
        if rounded >= 60 {
            let m = rounded / 60
            let s = rounded % 60
            return s == 0 ? "\(m)m" : "\(m)m \(s)s"
        }
        return "\(rounded)s"
    }
}

// MARK: - 11. SLIM HEADER AND KEYBOARD CHROME
extension MeetingDetailView {
    /// The page header: a crumb back to where the meeting was opened from, the title (still
    /// editable in place), a gray meta line, and on the right the document switch, or the Stop
    /// control of a live recording. Every other action sits in the action panel.
    func slimHeader(_ meeting: MeetingRecord) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // One 48 point line, as Raycast's detail header: crumb, title, state, meta, switch.
            HStack(alignment: .center, spacing: rem(10)) {
                if let onBack {
                    backCrumb(onBack)
                        .fixedSize()
                }
                MarqueeTitleTextField(
                    text: $editableTitle,
                    // A point size for MuesliTheme.font(size:), which applies the zoom itself.
                    titleSize: MeetingDetailHeaderLogic.titleSize,
                    onSubmit: { controller.updateMeetingTitle(id: meeting.id, title: editableTitle) },
                    onTextChange: { debounceSaveTitle(meetingID: meeting.id) }
                )
                .frame(maxWidth: MeetingDetailHeaderLogic.titleWidth(editableTitle, pointSize: rem(MeetingDetailHeaderLogic.titleSize)))
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(2)
                headerStatus(meeting)
                    .fixedSize()
                metaRow(meeting)
                    .layoutPriority(-1)
                Spacer(minLength: rem(12))
                headerControls(meeting)
                    .fixedSize()
            }
            .padding(.horizontal, rem(16))
            .frame(minHeight: rem(MeetingDetailHeaderLogic.headerHeight))

            VStack(alignment: .leading, spacing: rem(10)) {
                threadBreadcrumb

                MeetingMediaView(meeting: meeting, controller: controller, appState: appState, showsStartControl: !isInProgress, playback: isInProgress ? nil : playback)

                activeMeetingAudioWarningBanner(for: meeting)

                if !showsManualNotesEditor(for: meeting), isRawTranscript(meeting), documentMode == .notes {
                    transcriptCTA
                }
            }
            .padding(.horizontal, rem(16))
            // Only a header with something under its line takes the extra room, so a plain
            // meeting's header stays one 48 point line.
            .padding(.bottom, headerHasExtras(meeting) ? rem(10) : 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("meeting.header.standard")
    }

    private func headerHasExtras(_ meeting: MeetingRecord) -> Bool {
        threadContext != nil
            || isInProgress
            || MeetingsListLogic.hasSavedRecording(meeting)
            || (!showsManualNotesEditor(for: meeting) && isRawTranscript(meeting) && documentMode == .notes)
    }

    private func backCrumb(_ onBack: @escaping () -> Void) -> some View {
        HStack(spacing: rem(6)) {
            Button(action: onBack) {
                HStack(spacing: rem(4)) {
                    Text(MeetingDetailHeaderLogic.crumb(forBackLabel: backLabel))
                        .font(MuesliTheme.font(size: 13))
                    Text("›")
                        .font(MuesliTheme.font(size: 13))
                }
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(minHeight: rem(20))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Escape still goes back; the crumb's tooltip names the key the header no longer draws.
            .help("\(backLabel) (esc)")
            .accessibilityLabel(backLabel)
            .accessibilityHint("Escape")
        }
    }

    /// The live and working states keep their indicators: coral for a recording with its clock,
    /// amber while it is paused, prepared or processed.
    @ViewBuilder
    private func headerStatus(_ meeting: MeetingRecord) -> some View {
        switch meeting.status {
        case .recording:
            if isPreparingThisMeeting(meeting) {
                MuesliBadge(text: "Preparing", tone: .warning)
            } else {
                recordingStatus(for: meeting)
                    .padding(.horizontal, rem(6))
                    .padding(.vertical, rem(2))
                    .background((appState.isMeetingRecordingPaused ? MuesliTheme.transcribing : MuesliTheme.recording)
                        .opacity(MuesliTheme.opacitySubtle), in: RoundedRectangle(cornerRadius: rem(6)))
            }
        case .processing:
            MuesliBadge(text: "Processing", tone: .warning)
        case .failed:
            MuesliBadge(text: "Failed", tone: .destructive)
        case .completed, .noteOnly:
            EmptyView()
        }
    }

    private func metaRow(_ meeting: MeetingRecord) -> some View {
        HStack(spacing: rem(8)) {
            Text(MeetingDetailHeaderLogic.metaLine(
                startTime: meeting.startTime,
                durationSeconds: meeting.durationSeconds,
                showsDuration: !isInProgress,
                isGranolaImport: meeting.source == .granolaImport,
                people: peopleNames
            ))
            .font(MuesliTheme.font(size: 13))
            .monospacedDigit()
            .foregroundStyle(MuesliTheme.textTertiary)
            .lineLimit(1)
            .truncationMode(.tail)
            .overlay(alignment: .bottomLeading) {
                // The people control stays mounted, out of sight, so "Edit people…" opens its
                // own popover under the meta line and the people it adds come back here.
                MeetingParticipantsView(meetingID: meeting.id, controller: controller, openRequest: peopleOpenRequest)
                    .frame(width: 1, height: 1)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if let folderID = meeting.folderID, let path = MeetingsListLogic.folderPath(folderID, folders: appState.folders) {
                MuesliBadge(text: path, tone: .neutral, neutralInk: MuesliTheme.textSecondary)
                    .lineLimit(1)
                    .accessibilityLabel("Folder \(path)")
            }
            if let label = SyncOriginDisplay.badgeLabel(forMeetingSource: meeting.source) {
                SyncOriginBadge(label: label, help: SyncOriginDisplay.help(forMeetingSource: meeting.source))
            }
        }
    }

    /// At most one control beside the header: the Notes and Transcript switch on a finished
    /// meeting, Stop on a live one so it never hides behind a key, and Re-transcribe on a failed
    /// meeting whose recording was saved, which is the only way back from that state.
    @ViewBuilder
    private func headerControls(_ meeting: MeetingRecord) -> some View {
        if meeting.status == .recording {
            HStack(spacing: MuesliTheme.spacing8) {
                if showsManualNotesEditor(for: meeting), !recordingSideBySide {
                    MuesliSegmentedSwitch(
                        options: [RecordingContentMode.notes, .live],
                        selection: $recordingMode,
                        accessibilityLabel: "",
                        selectedKind: .tinted,
                        size: .compact,
                        title: { $0 == .notes ? "Notes" : "Live" }
                    )
                    .fixedSize()
                }
                if isPreparingThisMeeting(meeting) {
                    cancelMeetingPreparationButton
                } else {
                    stopRecordingButton
                }
            }
        } else if !showsManualNotesEditor(for: meeting) {
            documentSwitch
                .fixedSize()
                .accessibilityIdentifier("meeting.documentSwitch")
        } else if Self.showsRecordingRecoveryAction(for: meeting) {
            recordingRecoveryHeaderAction(for: meeting)
                .fixedSize()
        }
    }

    /// Notes and Transcript as Raycast's segmented control: each segment carries its own key cap,
    /// the selected one a Mist plate.
    private var documentSwitch: some View {
        HStack(spacing: 0) {
            documentSegment(.notes, title: "Notes", shortcut: MeetingDetailShortcuts.notes)
            documentSegment(.transcript, title: "Transcript", shortcut: MeetingDetailShortcuts.transcript)
        }
        .padding(rem(2))
        .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(7)))
        .overlay {
            RoundedRectangle(cornerRadius: rem(7))
                .strokeBorder(MuesliTheme.listBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .disabled(isEditingNotes || isEditingTranscript)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Notes or transcript")
    }

    private func documentSegment(_ mode: MeetingDocumentMode, title: String, shortcut: MuesliShortcut) -> some View {
        let isOn = documentMode == mode
        return Button {
            documentMode = mode
        } label: {
            HStack(spacing: rem(6)) {
                Text(title)
                    .font(MuesliTheme.font(size: 12))
                    .foregroundStyle(isOn ? MuesliTheme.onAccent : MuesliTheme.textTertiary)
                MuesliShortcutHint(shortcut: shortcut)
            }
            .padding(.horizontal, rem(10))
            .frame(minHeight: rem(22))
            .background(isOn ? MuesliTheme.accent : Color.clear, in: RoundedRectangle(cornerRadius: rem(5)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(title) (\(shortcut.label))")
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    /// The page's keyboard, its action panel and the bar it publishes to the dashboard.
    func pageKeyboard<Content: View>(_ content: Content, meeting: MeetingRecord) -> some View {
        content
            .overlay(alignment: .bottomTrailing) {
                if panel.isOpen {
                    actionPanelOverlay(for: meeting)
                }
            }
            .muesliKeyMonitor(isActive: chrome != nil || onBack != nil,
                              editorShortcuts: MeetingDetailKeyLogic.editorShortcuts(isLive: meeting.status == .recording)) { command, focus in
                handlePageKey(command, focus: focus, meeting: meeting)
            }
            .onChange(of: barContent(for: meeting), initial: true) { _, content in
                chrome?.bar = content
            }
            .onChange(of: chrome?.primaryRequest) { _, _ in runPrimary(for: meeting) }
            .onChange(of: chrome?.actionsRequest) { _, _ in togglePanel() }
            .onChange(of: panel.query) { _, _ in panel.selection = nil }
            .task(id: meeting.id) { await reloadPeople(meetingID: meeting.id) }
            .onDisappear { chrome?.closeChatPanel() }
            .onAppear {
                switch openPanelOnAppear {
                case .actions: panel.open()
                case .chat: chrome?.toggleChatPanel()
                case .none: break
                }
            }
    }

    /// The prompts the action panel opens: a rename and a new folder for a move.
    func pageAlerts<Content: View>(_ content: Content, meeting: MeetingRecord) -> some View {
        content
            .alert("Rename meeting", isPresented: $showRename) {
                TextField("Meeting title", text: $renameText)
                Button("Rename") { rename(meeting, to: renameText) }
                Button("Cancel", role: .cancel) {}
            }
            .alert("New Folder", isPresented: $panelNewFolder) {
                TextField("Folder name", text: $panelNewFolderName)
                Button("Create") {
                    let name = panelNewFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    controller.createFolderAndMoveMeeting(name: name, meetingID: meeting.id)
                    showToast("Moved to \(name)")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Create a new folder and move this meeting into it.")
            }
    }

    // MARK: - PAGE STATE

    private func chromeState(for meeting: MeetingRecord) -> MeetingDetailChromeState {
        let memory = controller.visualMemory
        let retranscribable = meeting.savedRecordingPath?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            && meeting.status != .recording && meeting.status != .noteOnly
        return MeetingDetailChromeState(
            status: meeting.status,
            documentMode: documentMode,
            isGranolaImport: meeting.source == .granolaImport,
            canResume: controller.canResumeFinishedMeeting(meeting) && !appState.isMeetingRecording && !appState.isMeetingStarting,
            hasSavedRecording: transcriptPlayback(for: meeting) != nil,
            canDelete: controller.canDeleteMeeting(meeting),
            canSummarize: hasApiKey,
            canRetranscribe: retranscribable && controller.canRetranscribeMeeting(meeting),
            hasFolders: !appState.folders.isEmpty,
            hasRestorableNotes: regenerateUndo.restorableNotes(for: meeting.id, currentNotes: meeting.formattedNotes) != nil,
            hasPendingTemplate: hasPendingTemplateChange(for: meeting),
            isCapturing: appState.isMeetingRecording,
            isPaused: appState.isMeetingRecordingPaused,
            isPreparing: isPreparingThisMeeting(meeting),
            canRecordScreen: meeting.status == .recording && memory.recordingMeetingID != meeting.id
                && !memory.isPreparing && !memory.isFinalizing && !appState.isMeetingRecordingPaused
                && !isPreparingThisMeeting(meeting),
            isSummarizing: isSummarizing,
            isRetranscribing: isRetranscribing,
            isEditing: isEditingNotes || isEditingTranscript
        )
    }

    func barContent(for meeting: MeetingRecord) -> MeetingsActionBarContent {
        let state = chromeState(for: meeting)
        let title: String
        switch meeting.status {
        case .recording: title = "Live notes"
        case .processing: title = "Processing"
        case .completed: title = documentMode == .transcript ? "Transcript" : "Notes"
        case .noteOnly, .failed: title = "Notes"
        }
        return MeetingsActionBarContent(
            title: title,
            detail: nil,
            toast: toast,
            primaryLabel: MeetingDetailPrimaryAction.resolve(state).label
        )
    }

    // MARK: - ACTIONS

    private func actionSections(for meeting: MeetingRecord) -> [MuesliActionSection] {
        MeetingDetailActionLogic.groups(chromeState(for: meeting)).map { group in
            MuesliActionSection(id: group.id, title: group.title, actions: group.items.map { item in
                MuesliAction(
                    id: item.id.rawValue,
                    title: item.title,
                    symbol: item.symbol,
                    shortcut: item.shortcut,
                    role: item.isDestructive ? .destructive : .normal,
                    isEnabled: item.isEnabled,
                    shortcutIsMenuOwned: item.shortcutIsMenuOwned,
                    children: item.opensPage ? actionPage(item.id, meeting: meeting) : nil,
                    perform: { perform(item.id, meeting: meeting) }
                )
            })
        }
    }

    private func perform(_ id: MeetingDetailActionItem.ID, meeting: MeetingRecord) {
        switch id {
        case .copy: runPrimary(for: meeting)
        case .notes: documentMode = .notes
        case .transcript: documentMode = .transcript
        case .ask: chrome?.toggleChatPanel()
        case .resume: controller.resumeFinishedMeeting(meetingID: meeting.id)
        case .followUp: controller.startFollowUpMeeting(fromMeetingID: meeting.id)
        case .pauseRecording: controller.toggleMeetingRecordingPause()
        case .stopRecording:
            flushTitleSave(meetingID: meeting.id)
            controller.stopMeetingRecording()
        case .markMoment:
            manualEditorCommand = MarkdownEditorCommand(kind: .mark)
            recordingMode = .notes
        case .recordScreen: controller.startMeetingScreenRecording()
        case .discardRecording: controller.discardMeetingWithConfirmation()
        case .playPause: playback.toggle()
        case .regenerate: beginSummary(for: meeting)
        case .applyRestore:
            if let previous = regenerateUndo.restorableNotes(for: meeting.id, currentNotes: meeting.formattedNotes) {
                controller.updateMeetingNotes(id: meeting.id, notes: previous)
                if let updated = controller.meeting(id: meeting.id) { syncLocalState(with: updated) }
                regenerateUndo.clear()
                showToast("Put back the notes from before the last Regenerate")
            }
        case .edit: toggleEditing(for: meeting)
        case .rename:
            renameText = editableTitle
            showRename = true
        case .people: peopleOpenRequest &+= 1
        case .showRecording:
            if let path = meeting.savedRecordingPath { controller.revealMeetingRecordingInFinder(path: path) }
        case .delete: showDeleteConfirmation = true
        case .export, .regenerateWith, .template, .retranscribe, .move:
            break
        }
    }

    /// The second page of an action that offers choices.
    private func actionPage(_ id: MeetingDetailActionItem.ID, meeting: MeetingRecord) -> [MuesliActionSection]? {
        switch id {
        case .export: return exportPage(meeting)
        case .regenerateWith: return regeneratePage(meeting)
        case .template: return templatePage(meeting)
        case .retranscribe: return retranscribePage(meeting)
        case .move: return folderPage(meeting)
        default: return nil
        }
    }

    private func exportPage(_ meeting: MeetingRecord) -> [MuesliActionSection] {
        let current: MeetingExportContent = documentMode == .transcript ? .transcript : .notes
        return [MuesliActionSection(id: "export-options", actions: [
            MuesliAction(id: "export-current", title: documentMode == .transcript ? "Export transcript" : "Export notes",
                         symbol: documentMode == .transcript ? "text.quote" : "doc.text") {
                MeetingExporter.export(meeting: meeting, content: current,
                    notesOverride: Self.notesExportOverride(for: meeting, citation: citationTarget(for: meeting)?.citation, showsMyNotes: showsMyNotes),
                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id))
            },
            MuesliAction(id: "export-full", title: "Export full meeting", symbol: "doc.on.doc") {
                MeetingExporter.export(meeting: meeting, content: .fullMeeting,
                    speakerNames: controller.speakerDisplayNames(meetingID: meeting.id))
            },
        ])]
    }

    private func regeneratePage(_ meeting: MeetingRecord) -> [MuesliActionSection] {
        let configured = appState.selectedMeetingSummaryBackend
        var first: [MuesliAction] = []
        if controller.canUseSummaryProvider(configured) {
            first.append(MuesliAction(id: "summary-settings", title: "Use Settings (\(configured.label))", symbol: "sparkles") {
                beginSummary(for: meeting)
            })
        } else {
            first.append(MuesliAction(id: "summary-configure", title: "Configure \(configured.label) in Settings…", symbol: "gearshape") {
                controller.openHistoryWindow(tab: .settings)
            })
        }
        let providers = MeetingSummaryBackendOption.all.filter { controller.canUseSummaryProvider($0) }.map { provider in
            var models = provider.summaryModels(config: appState.config, openRouterModels: appState.openRouterSummaryModels).map { model in
                MuesliAction(id: "summary-\(provider.backend)-\(model.id)", title: model.label, symbol: "cpu") {
                    beginSummary(for: meeting, summaryConfig: provider.summaryConfiguration(from: appState.config, model: model.id))
                }
            }
            if provider == .openRouter, case .failed = appState.openRouterSummaryCatalogState {
                models.append(MuesliAction(id: "summary-openrouter-retry", title: "Retry loading models", symbol: "arrow.clockwise") {
                    controller.loadOpenRouterModels(.text, force: true)
                })
            }
            return MuesliAction(id: "summary-provider-\(provider.backend)", title: provider.label, symbol: "server.rack",
                                isEnabled: !models.isEmpty,
                                children: [MuesliActionSection(id: "summary-models-\(provider.backend)", actions: models)])
        }
        var sections = [MuesliActionSection(id: "summary-default", actions: first)]
        if !providers.isEmpty {
            sections.append(MuesliActionSection(id: "summary-providers", title: "Providers", actions: providers))
        }
        return sections
    }

    private func templatePage(_ meeting: MeetingRecord) -> [MuesliActionSection] {
        func option(_ id: String, _ title: String, _ icon: String) -> MuesliAction {
            MuesliAction(id: "template-\(id)", title: title, symbol: pendingTemplateID == id ? "checkmark" : icon) {
                selectTemplate(id, for: meeting)
                // A finished meeting keeps its notes until the choice is applied with Regenerate.
                guard meeting.status == .completed, id != controller.meetingTemplateSnapshot(for: meeting).id else { return }
                showToast("\(title) chosen. Apply it with \(MeetingDetailShortcuts.regenerate.label)")
            }
        }
        var sections = [MuesliActionSection(id: "template-auto", actions: [
            option(MeetingTemplates.autoID, MeetingTemplates.auto.title, MeetingTemplates.auto.icon),
        ])]
        sections.append(MuesliActionSection(id: "template-builtin", title: "Built-in templates",
                                            actions: controller.builtInMeetingTemplates().map { option($0.id, $0.title, $0.icon) }))
        let custom = controller.customMeetingTemplates()
        if !custom.isEmpty {
            sections.append(MuesliActionSection(id: "template-custom", title: "Custom templates", actions: custom.map { template in
                option(template.id, template.name, MeetingTemplates.customDefinition(from: template).icon)
            }))
        }
        sections.append(MuesliActionSection(id: "template-manage", actions: [
            MuesliAction(id: "template-manage", title: "Manage templates…", symbol: "slider.horizontal.3") {
                controller.showMeetingTemplatesManager()
            },
        ]))
        return sections
    }

    private func retranscribePage(_ meeting: MeetingRecord) -> [MuesliActionSection] {
        let models = BackendOption.downloadedMeetingTranscription
        guard !models.isEmpty else {
            return [MuesliActionSection(id: "retranscribe-none", actions: [
                MuesliAction(id: "retranscribe-download", title: "Download a meeting model in Settings", symbol: "arrow.down.circle",
                             isEnabled: false),
            ])]
        }
        return [MuesliActionSection(id: "retranscribe-models", actions: models.map { model in
            MuesliAction(id: "retranscribe-\(model.model)", title: model.label, symbol: "waveform") {
                pendingRetranscriptionBackend = model
            }
        })]
    }

    private func folderPage(_ meeting: MeetingRecord) -> [MuesliActionSection] {
        var folders = [
            MuesliAction(id: "folder-none", title: "Unfiled", symbol: meeting.folderID == nil ? "checkmark" : "tray") {
                controller.moveMeeting(id: meeting.id, toFolder: nil)
                showToast("Moved to Unfiled")
            },
        ]
        for folder in appState.folders {
            let path = MeetingsListLogic.folderPath(folder.id, folders: appState.folders) ?? folder.name
            folders.append(MuesliAction(id: "folder-\(folder.id)", title: path,
                                        symbol: meeting.folderID == folder.id ? "checkmark" : "folder") {
                controller.moveMeeting(id: meeting.id, toFolder: folder.id)
                showToast("Moved to \(folder.name)")
            })
        }
        return [
            MuesliActionSection(id: "folders", actions: folders),
            MuesliActionSection(id: "folder-create", actions: [
                MuesliAction(id: "folder-new", title: "New folder…", symbol: "folder.badge.plus") {
                    panelNewFolderName = ""
                    panelNewFolder = true
                },
            ]),
        ]
    }

    // MARK: - PANEL AND KEYS

    private func actionPanelOverlay(for meeting: MeetingRecord) -> some View {
        let root = actionSections(for: meeting)
        return ZStack(alignment: .bottomTrailing) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { panel.close() }
                .accessibilityHidden(true)
            MuesliActionPanel(
                pageTitle: panel.pageTitle,
                sections: panel.visibleSections(root: root),
                selectedID: panel.selectedID(root: root),
                query: $panel.query,
                onRun: { run($0) }
            )
            .padding(.trailing, rem(8))
            .padding(.bottom, rem(6))
        }
    }

    private func togglePanel() {
        if panel.isOpen {
            panel.close()
        } else {
            chrome?.closeChatPanel()
            panel.open()
        }
    }

    private func run(_ action: MuesliAction) {
        guard let action = panel.run(action) else { return }
        action.perform()
    }

    /// Return copies what the page shows, with a toast in the bar to say so.
    func runPrimary(for meeting: MeetingRecord) {
        let primary = MeetingDetailPrimaryAction.resolve(chromeState(for: meeting))
        controller.copyToClipboard(activeCopyText(for: meeting))
        showToast(primary.copiedToast)
    }

    private func handlePageKey(_ command: MuesliListCommand, focus: MuesliKeyRouting.Focus, meeting: MeetingRecord) -> Bool {
        let root = actionSections(for: meeting)
        if panel.isOpen {
            switch command {
            case .moveUp, .moveDown:
                panel.move(by: command == .moveUp ? -1 : 1, root: root)
            case .activate:
                let current = panel.selectedID(root: root)
                if let action = MuesliActionPanelLogic.flattened(panel.visibleSections(root: root)).first(where: { $0.id == current }) {
                    run(action)
                }
            case .escape:
                panel.back()
            case .shortcut(let shortcut):
                if shortcut == MeetingsBottomEdge.actionsShortcut { panel.close(); return true }
                if shortcut == MeetingsBottomEdge.askShortcut { panel.close(); chrome?.toggleChatPanel(); return true }
                guard let action = MuesliActionPanelLogic.action(for: shortcut, in: panel.currentSections(root: root)) else { return false }
                run(action)
            }
            return true
        }
        switch MeetingDetailKeyLogic.outcome(for: command, focus: focus,
                                             chatOpen: chrome?.chatPanelOpen == true, canGoBack: onBack != nil,
                                             editorShortcuts: MeetingDetailKeyLogic.editorShortcuts(isLive: meeting.status == .recording)) {
        case .back:
            onBack?()
        case .closeChat:
            chrome?.closeChatPanel()
        case .toggleChat:
            chrome?.toggleChatPanel()
        case .toggleActions:
            togglePanel()
        case .runPrimary:
            runPrimary(for: meeting)
        case .action(let shortcut):
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: root) else { return false }
            run(action)
        case .ignore:
            return false
        }
        return true
    }

    // MARK: - HELPERS

    private func rename(_ meeting: MeetingRecord, to text: String) {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != meeting.title else { return }
        titleSaveTask?.cancel()
        editableTitle = title
        controller.updateMeetingTitle(id: meeting.id, title: title)
        showToast("Renamed to \(title)")
    }

    private func showToast(_ text: String) {
        toast = text
        toastGeneration &+= 1
        let generation = toastGeneration
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if toastGeneration == generation { toast = nil }
        }
    }

    private func reloadPeople(meetingID: Int64) async {
        let found = (try? await controller.meetingParticipants(meetingID: meetingID)) ?? []
        guard !Task.isCancelled, meeting?.id == meetingID else { return }
        peopleNames = found.map(\.displayName)
    }
}

// MARK: - 12. VIEW EXTENSION
private extension View {
    func recordingControlsBackground() -> some View {
        padding(rem(4))
            .background(MuesliTheme.backgroundRaised)
            .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
            .overlay(
                RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                    .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
            )
    }

    @ViewBuilder
    func manualNotesEditorChrome(compact: Bool) -> some View {
        if compact {
            self
        } else {
            clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                .overlay(
                    RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                        .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                )
        }
    }
}

// MARK: - 13. MARQUEE TITLE TEXT FIELD
struct MarqueeTitleTextField: View {
    @Binding var text: String
    // A point size for MuesliTheme.font(size:), which applies the zoom itself.
    var titleSize: CGFloat = 30
    let onSubmit: () -> Void
    let onTextChange: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false
    @State private var contentWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var marqueeOffset: CGFloat = 0
    @State private var marqueeRunID = UUID()
    @FocusState private var isTitleFocused: Bool

    private var titleFont: Font { MuesliTheme.font(size: titleSize, weight: .bold) }

    var body: some View {
        // AppKit clips the custom font in the unfocused field cell, while its
        // focused editor renders correctly. Use SwiftUI text for presentation
        // and keep the native field mounted for focus, selection, and undo.
        TextField("Meeting Title", text: $text)
            .font(titleFont)
            .foregroundStyle(isTitleFocused ? MuesliTheme.textPrimary : Color.clear)
            .textFieldStyle(.plain)
            .lineLimit(1)
            .fixedSize(horizontal: false, vertical: true)
            .focused($isTitleFocused)
            .onSubmit(onSubmit)
            .onChange(of: text) { _, _ in
                onTextChange()
                restartMarqueeIfNeeded()
            }
            .onChange(of: isTitleFocused) { _, _ in
                restartMarqueeIfNeeded()
            }
            .padding(.vertical, rem(4))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Text(text.isEmpty ? "Meeting Title" : text)
                    .font(titleFont)
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: shouldShowMarquee, vertical: true)
                    .offset(x: marqueeOffset)
                    .opacity(isTitleFocused ? 0 : 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .clipped()
        .contentShape(Rectangle())
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: TitleContainerWidthPreferenceKey.self, value: proxy.size.width)
            }
        )
        .overlay(
            Text(text.isEmpty ? "Meeting Title" : text)
                .font(titleFont)
                .fontWeight(.bold)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .hidden()
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: TitleContentWidthPreferenceKey.self, value: proxy.size.width)
                    }
                )
                .allowsHitTesting(false)
        )
        .onTapGesture {
            isTitleFocused = true
        }
        .onPreferenceChange(TitleContainerWidthPreferenceKey.self) { width in
            guard abs(containerWidth - width) > 0.5 else { return }
            containerWidth = width
            restartMarqueeIfNeeded()
        }
        .onPreferenceChange(TitleContentWidthPreferenceKey.self) { width in
            guard abs(contentWidth - width) > 0.5 else { return }
            contentWidth = width
            restartMarqueeIfNeeded()
        }
        .onHover { hovering in
            isHovering = hovering
            restartMarqueeIfNeeded()
        }
        .onChange(of: reduceMotion) { _, _ in
            restartMarqueeIfNeeded()
        }
    }

    private var overflowDistance: CGFloat {
        max(contentWidth - containerWidth, 0)
    }

    /// Reduce Motion keeps the truncated, editable title instead of scrolling it.
    private var shouldShowMarquee: Bool {
        !reduceMotion && containerWidth > 0 && isHovering && !isTitleFocused && overflowDistance > rem(24)
    }

    private func restartMarqueeIfNeeded() {
        guard shouldShowMarquee else {
            if marqueeOffset != 0 {
                let runID = UUID()
                marqueeRunID = runID
                withAnimation(MuesliMotion.animation(.easeOut(duration: 0.18), reduceMotion: reduceMotion)) {
                    marqueeOffset = 0
                }
            }
            return
        }

        let runID = UUID()
        marqueeRunID = runID

        marqueeOffset = 0
        let distance = overflowDistance + rem(28)
        // 42 is a scroll speed in points per second, not a length; the 3 to 12 second clamp bounds it at any zoom.
        let duration = min(max(Double(distance) / 42.0, 3.0), 12.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard marqueeRunID == runID, shouldShowMarquee else { return }
            withAnimation(.linear(duration: duration).repeatForever(autoreverses: false)) {
                marqueeOffset = -distance
            }
        }
    }
}

// MARK: - 14. TITLE CONTAINER WIDTH PREFERENCE KEY
private struct TitleContainerWidthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - 15. TITLE CONTENT WIDTH PREFERENCE KEY
private struct TitleContentWidthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - 16. TRANSCRIPT CHAT MESSAGE
struct TranscriptChatMessage: Identifiable, Equatable {
    let id: Int
    let timestamp: String?
    let speaker: String?
    let text: String

    var isUser: Bool {
        speaker?.localizedCaseInsensitiveCompare("You") == .orderedSame
    }

    static func messages(from transcript: String, startingAt firstID: Int = 0) -> [TranscriptChatMessage] {
        let normalized = transcript.replacingOccurrences(of: "\r\n", with: "\n")
        let rawLines = normalized
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)

        var messages: [TranscriptChatMessage] = []
        for rawLine in rawLines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parsed = parseLine(line, id: firstID + messages.count)
            messages.append(parsed)
        }

        return messages
    }

    private static func parseLine(_ line: String, id: Int) -> TranscriptChatMessage {
        if line.hasPrefix("["),
           let timestampEnd = line.firstIndex(of: "]") {
            let timestamp = String(line[line.index(after: line.startIndex)..<timestampEnd])
            let remainderStart = line.index(after: timestampEnd)
            let remainder = line[remainderStart...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let speakerText = splitSpeakerAndText(remainder)
            return TranscriptChatMessage(
                id: id,
                timestamp: timestamp.isEmpty ? nil : timestamp,
                speaker: speakerText.speaker,
                text: speakerText.text
            )
        }

        let speakerText = splitSpeakerAndText(line)
        return TranscriptChatMessage(
            id: id,
            timestamp: nil,
            speaker: speakerText.speaker,
            text: speakerText.text
        )
    }

    private static func splitSpeakerAndText(_ text: String) -> (speaker: String?, text: String) {
        guard let separator = text.firstIndex(of: ":") else {
            return (nil, text)
        }

        let candidate = text[..<separator].trimmingCharacters(in: .whitespacesAndNewlines)
        guard isLikelySpeakerLabel(candidate) else {
            return (nil, text)
        }

        let bodyStart = text.index(after: separator)
        let body = text[bodyStart...].trimmingCharacters(in: .whitespacesAndNewlines)
        return (candidate, body.isEmpty ? text : body)
    }

    private static func isLikelySpeakerLabel(_ label: String) -> Bool {
        guard !label.isEmpty, label.count <= 32 else { return false }
        if label.localizedCaseInsensitiveCompare("You") == .orderedSame { return true }
        if label.localizedCaseInsensitiveCompare("Others") == .orderedSame { return true }
        if label.localizedCaseInsensitiveCompare("Multiple speakers") == .orderedSame { return true }
        if label.localizedCaseInsensitiveCompare("Unknown speaker") == .orderedSame { return true }
        if label.range(of: #"^Speaker\s+\d+$"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }
        // In-room speakers from microphone diarization; unnumbered when not attributable.
        if label.range(of: #"^Local speaker(\s+\d+)?$"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }
        return false
    }
}

extension TranscriptChatMessage {
    /// The first line of a transcript always opens a turn, and after that a turn
    /// opens only when the speaker changes, so a run of lines from one speaker
    /// carries a single header instead of repeating it line by line.
    static func startsSpeakerTurn(at index: Int, in messages: [TranscriptChatMessage]) -> Bool {
        guard index > 0, index < messages.count else { return index == 0 }
        return messages[index].speaker != messages[index - 1].speaker
    }
}

// MARK: - TRANSCRIPT FIND
/// The counting, filtering and stepping rules behind the find bar, kept free of
/// view state so they can be checked without a rendered transcript.
enum TranscriptFind {
    /// Where Command F should send the reader when a meeting may or may not be open.
    enum CommandFTarget: Equatable {
        case transcriptFind
        case globalSearch
    }

    /// Whether an open meeting has a find field that can answer Command F.
    static func offersFind(status: MeetingStatus, transcript: String) -> Bool {
        status != .recording && !transcript.isEmpty
    }

    static func commandFTarget(meetingOpen: Bool, shift: Bool) -> CommandFTarget {
        // Shift makes the shortcut mean the window-wide search no matter where the reader is.
        if shift { return .globalSearch }
        return meetingOpen ? .transcriptFind : .globalSearch
    }

    static func visibleMessages(_ messages: [TranscriptChatMessage], speaker: String?) -> [TranscriptChatMessage] {
        guard let speaker else { return messages }
        return messages.filter { $0.speaker == speaker }
    }

    /// Speakers are listed in the order they first talk, so the menu mirrors the transcript.
    static func speakers(in messages: [TranscriptChatMessage]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for message in messages {
            guard let speaker = message.speaker, seen.insert(speaker).inserted else { continue }
            ordered.append(speaker)
        }
        return ordered
    }

    static func matchIDs(in messages: [TranscriptChatMessage], query: String, speaker: String?) -> [Int] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return messages
            .filter { message in
                guard speaker == nil || message.speaker == speaker else { return false }
                return message.text.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
            .map(\.id)
    }

    /// One step through the matches in either direction, wrapping at both ends.
    /// A reader who has not stepped yet starts at the first match going forward and
    /// at the last one going backward, which is what the arrow beside the counter promises.
    static func step(from index: Int?, count: Int, forward: Bool) -> Int? {
        guard count > 0 else { return nil }
        guard let index else { return forward ? 0 : count - 1 }
        let next = forward ? index + 1 : index - 1
        if next < 0 { return count - 1 }
        if next >= count { return 0 }
        return next
    }

    static func counterLabel(index: Int?, count: Int) -> String {
        guard count > 0 else { return "No matches" }
        return "\((index ?? 0) + 1) of \(count)"
    }
}

// MARK: - 17. RELATED MEETINGS SECTION
private struct RelatedMeetingsSection: View {
    let meetingID: Int64
    let controller: MuesliController
    @State private var meetings: [RelatedMeeting] = []
    @State private var limit = 5
    @State private var requestID = UUID()
    @State private var navigationTask: Task<Void, Never>?
    @State private var hasMore = false
    @State private var loadingMore = false

    var body: some View {
        Group {
            if !meetings.isEmpty {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                    Text("Meetings with shared people").font(MuesliTheme.title3())
                    ForEach(meetings.prefix(limit)) { meeting in
                        Button {
                            navigationTask?.cancel()
                            navigationTask = Task { await controller.showRelatedMeeting(id: meeting.meetingID, from: meetingID) }
                        } label: {
                            VStack(alignment: .leading, spacing: rem(4)) {
                                Text(meeting.title).font(MuesliTheme.body())
                                Text(meeting.sharedNames.joined(separator: ", ") + " · " + MeetingBrowserLogic.formatStartTime(meeting.startTime))
                                    .font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                            }.frame(maxWidth: .infinity, minHeight: rem(28), alignment: .leading)
                        }.buttonStyle(.muesli(.quiet))
                    }
                    if meetings.count > limit || hasMore {
                        Button {
                            if meetings.count > limit { limit += 10 }
                            else { Task { await loadMore() } }
                        } label: {
                            Text("Show more")
                                .frame(minHeight: rem(28))
                        }
                        .buttonStyle(.muesli(.quiet))
                        .disabled(loadingMore)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: meetingID) { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .meetingParticipantsDidChange)) { _ in
            Task { await reload() }
        }
        .onDisappear { requestID = UUID(); navigationTask?.cancel() }
    }

    private func reload() async {
        let token = UUID()
        requestID = token
        do {
            let found = try await controller.relatedMeetings(meetingID: meetingID, limit: 100)
            guard requestID == token, !Task.isCancelled else { return }
            meetings = found; hasMore = found.count == 100; limit = 5
        } catch {
            guard requestID == token, !Task.isCancelled else { return }
            meetings = []
        }
    }

    private func loadMore() async {
        guard !loadingMore else { return }
        loadingMore = true
        defer { loadingMore = false }
        let token = requestID
        do {
            let found = try await controller.relatedMeetings(meetingID: meetingID, limit: 100, offset: meetings.count)
            guard requestID == token, !Task.isCancelled else { return }
            meetings.append(contentsOf: found); hasMore = found.count == 100; limit += 10
        } catch { hasMore = false }
    }
}

// MARK: - 18. MEETING TRANSCRIPT VIEW

/// Places a transcript line inside the saved recording. A transcript time is a clock time
/// stamped from the meeting start, so a line's place in the recording is the distance
/// between two clocks on the meeting's day rather than a stored number of seconds.
enum TranscriptPlayback {
    /// Seconds into the recording for a transcript clock time, or nil when it cannot be placed.
    static func offset(
        lineTime: String,
        meetingStart: Date,
        recordingDuration: TimeInterval,
        calendar: Calendar
    ) -> TimeInterval? {
        guard let lineSecond = secondOfDay(lineTime) else { return nil }
        let start = calendar.dateComponents([.hour, .minute, .second], from: meetingStart)
        let startSecond = (start.hour ?? 0) * 3600 + (start.minute ?? 0) * 60 + (start.second ?? 0)
        var delta = TimeInterval(lineSecond - startSecond)
        // A line stamped earlier in the day belongs to the previous evening, which only a
        // meeting that ran across midnight can produce.
        if delta < 0 { delta += 86_400 }
        guard delta >= 0, delta <= recordingDuration else { return nil }
        return delta
    }

    /// The message id being spoken at a playback time: the last line whose offset is at or before it.
    static func activeLineID(at time: TimeInterval, lines: [(id: Int, offset: TimeInterval)]) -> Int? {
        lines.last { $0.offset <= time }?.id
    }

    /// Seconds since midnight for an `HH:mm:ss` clock time, or nil when the text is not one.
    private static func secondOfDay(_ text: String) -> Int? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var values: [Int] = []
        for part in parts {
            // Only bare digits are a clock field, which keeps a sign or a stray unit out.
            guard part.count <= 2, part.allSatisfy(\.isNumber), let value = Int(part) else { return nil }
            values.append(value)
        }
        guard values[0] < 24, values[1] < 60, values[2] < 60 else { return nil }
        return values[0] * 3600 + values[1] * 60 + values[2]
    }
}

private struct MeetingTranscriptView: View {
    let transcript: String
    var highlightedRange: NSRange? = nil
    var speakerNames: MeetingSpeakerNamesModel?
    // The words a search opened the meeting with, shown in the find bar so the reader
    // can step through the rest of the matches.
    var presetFindQuery: String?
    var findFocusRequest: Int = 0
    /// The recording's transport, shared with the player in the header above, and where the
    /// meeting started, which turns a transcript clock time into a place in that recording.
    var playback: MeetingPlaybackModel? = nil
    var meetingStart: Date? = nil
    @State private var messages: [TranscriptChatMessage]
    @State private var lineOffsets: [Int: TimeInterval] = [:]
    @State private var findQuery = ""
    @State private var findSpeaker: String?
    @State private var findIndex: Int?
    @FocusState private var findFocused: Bool

    init(
        transcript: String,
        highlightedRange: NSRange? = nil,
        speakerNames: MeetingSpeakerNamesModel? = nil,
        presetFindQuery: String? = nil,
        findFocusRequest: Int = 0,
        playback: MeetingPlaybackModel? = nil,
        meetingStart: Date? = nil
    ) {
        self.transcript = transcript
        self.highlightedRange = highlightedRange
        self.speakerNames = speakerNames
        self.presetFindQuery = presetFindQuery
        self.findFocusRequest = findFocusRequest
        self.playback = playback
        self.meetingStart = meetingStart
        let parsed = TranscriptChatMessage.messages(from: transcript)
        _messages = State(initialValue: parsed)
        _lineOffsets = State(initialValue: Self.lineOffsets(in: parsed, playback: playback, meetingStart: meetingStart))
    }

    var body: some View {
        ScrollViewReader { proxy in
        VStack(spacing: MuesliTheme.spacing8) {
            if !messages.isEmpty {
                findBar(proxy: proxy)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if messages.isEmpty {
                        Text("No transcript available")
                            .font(MuesliTheme.body())
                            .foregroundStyle(MuesliTheme.textTertiary)
                            .frame(maxWidth: MuesliTheme.readingWidth, alignment: .leading)
                            .padding(MuesliTheme.spacing24)
                    } else {
                        // A speaker filter changes which lines are adjacent, so it has to drive
                        // the turn grouping as well as the rows it shows.
                        let shownMessages = TranscriptFind.visibleMessages(messages, speaker: findSpeaker)
                        // The line being heard is found among the lines on screen, so a speaker
                        // filter narrows what counts as the line under the playback clock.
                        let playbackLines: [(id: Int, offset: TimeInterval)] = shownMessages.compactMap { message in
                            lineOffsets[message.id].map { (id: message.id, offset: $0) }
                        }
                        ForEach(Array(shownMessages.enumerated()), id: \.element.id) { index, message in
                            TranscriptChatBubble(
                                message: message,
                                speakerNames: speakerNames,
                                startsTurn: TranscriptChatMessage.startsSpeakerTurn(at: index, in: shownMessages),
                                playbackOffset: lineOffsets[message.id],
                                playback: playback
                            )
                            .background(rowBackground(for: message.id))
                            .background {
                                activeLineBackground(for: message.id, lines: playbackLines)
                            }
                            .muesliSelectionOutline(message.id == currentMatchID)
                            .id(message.id)
                        }
                    }
                }
                .frame(maxWidth: MuesliTheme.readingWidth, alignment: .leading)
                .padding(.vertical, MuesliTheme.spacing16)
                // The page column already carries the inset, so the transcript starts at the
                // title's left edge and keeps the reading measure.
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onAppear {
                if let id = highlightedMessageID { proxy.scrollTo(id, anchor: .center) }
                applyPresetFindQuery(proxy: proxy)
            }
            .onChange(of: highlightedRange) { _, _ in if let id = highlightedMessageID { proxy.scrollTo(id, anchor: .center) } }
            .onChange(of: presetFindQuery) { _, _ in applyPresetFindQuery(proxy: proxy) }
            .onChange(of: transcript) { _, newTranscript in
                let parsed = TranscriptChatMessage.messages(from: newTranscript)
                messages = parsed
                lineOffsets = Self.lineOffsets(in: parsed, playback: playback, meetingStart: meetingStart)
            }
            .onChange(of: meetingStart) { _, newStart in
                lineOffsets = Self.lineOffsets(in: messages, playback: playback, meetingStart: newStart)
            }
            // A recording arrives once it is saved, and the lines it can be played from
            // have to be worked out again then.
            .onChange(of: hasPlayback) { _, _ in refreshLineOffsets() }
        }
        .onChange(of: findFocusRequest) { _, _ in findFocused = true }
        // A new query or a narrower speaker list renumbers the matches, so the old
        // position no longer names the same line.
        .onChange(of: findQuery) { _, _ in findIndex = nil }
        .onChange(of: findSpeaker) { _, _ in findIndex = nil }
        }
    }

    /// The find row lives in the reading column above the text it searches, so the
    /// field, the counter and the arrows sit where the reader is already looking.
    private func findBar(proxy: ScrollViewProxy) -> some View {
        HStack(spacing: MuesliTheme.spacing8) {
            TextField("", text: $findQuery)
                .textFieldStyle(.plain)
                .focused($findFocused)
                .muesliField("Find in transcript", value: findQuery, isFocused: findFocused, leadingSymbol: "magnifyingglass")
                .frame(maxWidth: rem(260))
                .onSubmit { step(forward: true, proxy: proxy) }
                .onKeyPress(.return, phases: .down) { press in
                    // A bare Return is already handled by submit, so only the reverse
                    // step is claimed here and everything else keeps its usual meaning.
                    guard press.modifiers.contains(.shift) else { return .ignored }
                    step(forward: false, proxy: proxy)
                    return .handled
                }
                .onExitCommand { findQuery = "" }

            if !findQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(TranscriptFind.counterLabel(index: findIndex, count: matchIDs.count))
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(MuesliTheme.textSecondary)
            }

            Button {
                step(forward: false, proxy: proxy)
            } label: {
                Image(systemName: "chevron.up")
                    .frame(width: rem(28), height: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Previous match")
            .disabled(matchIDs.isEmpty)

            Button {
                step(forward: true, proxy: proxy)
            } label: {
                Image(systemName: "chevron.down")
                    .frame(width: rem(28), height: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Next match")
            .disabled(matchIDs.isEmpty)

            Menu {
                Button("All speakers") { findSpeaker = nil }
                ForEach(TranscriptFind.speakers(in: messages), id: \.self) { speaker in
                    Button(speaker) { findSpeaker = speaker }
                }
            } label: {
                Text(findSpeaker ?? "All speakers")
                    .font(MuesliTheme.font(size: 12, weight: .medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .frame(maxWidth: MuesliTheme.readingWidth)
        .padding(.top, MuesliTheme.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var matchIDs: [Int] {
        TranscriptFind.matchIDs(in: messages, query: findQuery, speaker: findSpeaker)
    }

    private var matchIDSet: Set<Int> { Set(matchIDs) }

    private var currentMatchID: Int? {
        guard let findIndex, matchIDs.indices.contains(findIndex) else { return nil }
        return matchIDs[findIndex]
    }

    /// The current match wins over the citation highlight, which wins over a plain
    /// match, so one row never shows two competing states at once.
    private func rowBackground(for id: Int) -> Color {
        ownHighlight(for: id) ?? .clear
    }

    /// The background a find match or a citation gives a row, and nil when the row is
    /// left plain for the line being heard to tint.
    private func ownHighlight(for id: Int) -> Color? {
        if id == currentMatchID { return MuesliTheme.accentSubtle }
        if id == highlightedMessageID { return MuesliTheme.surfaceSelected }
        if matchIDSet.contains(id) { return MuesliTheme.accentSubtle }
        return nil
    }

    /// The tint of the line being heard sits under the row, and it is a view of its own so
    /// the playback clock reaches that one row instead of rebuilding the whole list.
    @ViewBuilder
    private func activeLineBackground(for id: Int, lines: [(id: Int, offset: TimeInterval)]) -> some View {
        if let playback {
            TranscriptActiveLineBackground(
                playback: playback,
                lines: lines,
                lineID: id,
                keepsOwnBackground: ownHighlight(for: id) != nil
            )
        }
    }

    /// Offsets are read once per transcript, because parsing a clock time for every line on
    /// every render would run at the playback clock's own rate.
    private static func lineOffsets(
        in messages: [TranscriptChatMessage],
        playback: MeetingPlaybackModel?,
        meetingStart: Date?
    ) -> [Int: TimeInterval] {
        // Without a model there is nothing to play, so no line carries an offset.
        guard playback != nil, let meetingStart else { return [:] }
        var offsets: [Int: TimeInterval] = [:]
        offsets.reserveCapacity(messages.count)
        for message in messages {
            guard let timestamp = message.timestamp else { continue }
            // The player's own length is the authority on where the recording ends, and it is
            // only known once the player has loaded, so each line is placed here without that
            // limit and the link asks the player before it offers itself.
            guard let offset = TranscriptPlayback.offset(
                lineTime: timestamp,
                meetingStart: meetingStart,
                recordingDuration: .infinity,
                calendar: .current
            ) else { continue }
            offsets[message.id] = offset
        }
        return offsets
    }

    private func refreshLineOffsets() {
        lineOffsets = Self.lineOffsets(in: messages, playback: playback, meetingStart: meetingStart)
    }

    private var hasPlayback: Bool { playback != nil }

    private func step(forward: Bool, proxy: ScrollViewProxy) {
        let ids = matchIDs
        guard let next = TranscriptFind.step(from: findIndex, count: ids.count, forward: forward) else {
            findIndex = nil
            return
        }
        findIndex = next
        proxy.scrollTo(ids[next], anchor: .center)
    }

    /// A preset query lands on its first match instead of leaving the reader at the top,
    /// and a cleared preset takes its words out of the bar so the next meeting starts empty.
    private func applyPresetFindQuery(proxy: ScrollViewProxy) {
        guard let presetFindQuery else {
            findQuery = ""
            findIndex = nil
            return
        }
        findQuery = presetFindQuery
        step(forward: true, proxy: proxy)
    }

    private var highlightedMessageID: Int? {
        guard let range = highlightedRange else { return nil }
        return MeetingChatDocumentTarget.transcriptMessageID(in: transcript, range: range)
    }
}

// MARK: - 19. TRANSCRIPT CHAT BUBBLE
struct TranscriptChatBubble: View {
    let message: TranscriptChatMessage
    var speakerNames: MeetingSpeakerNamesModel? = nil
    /// Only the first line of a speaker's run repeats the monogram and the header.
    var startsTurn: Bool = true
    /// Where this line starts in the saved recording, when the meeting has one to play.
    var playbackOffset: TimeInterval? = nil
    var playback: MeetingPlaybackModel? = nil
    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .top, spacing: MuesliTheme.spacing12) {
            if startsTurn {
                PeopleMonogram(name: monogramName, size: rem(28))
            } else {
                // A continued line keeps its text in the same column without a second circle.
                Color.clear.frame(width: rem(28), height: 1)
            }

            VStack(alignment: .leading, spacing: rem(2)) {
                if startsTurn && hasHeader {
                    header
                }
                Text(message.text)
                    .font(MuesliTheme.reading())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineSpacing(rem(5))
                    .textSelection(.enabled)
            }

            if !startsTurn, let timestamp = message.timestamp, let playback, let playbackOffset {
                TranscriptTimeLink(time: timestamp, offset: playbackOffset, playback: playback)
                    // The time keeps its column whether or not the pointer is here, so hovering
                    // never reflows the words beside it.
                    .opacity(isHovering ? 1 : 0)
                    .allowsHitTesting(isHovering)
            }
        }
        .padding(.vertical, startsTurn ? MuesliTheme.spacing8 : rem(2))
        .frame(maxWidth: .infinity, alignment: .leading)
        .onHover { isHovering = $0 }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing8) {
            if let speaker = message.speaker {
                if let speakerNames, SpeakerNameLayer.isGenericSpeakerLabel(speaker) {
                    MeetingSpeakerLabelMenu(label: speaker, model: speakerNames)
                } else {
                    Text(speaker)
                        .font(MuesliTheme.font(size: 13, weight: .semibold))
                        .foregroundStyle(MuesliTheme.textPrimary)
                }
            }
            if let timestamp = message.timestamp {
                if let playback, let playbackOffset {
                    TranscriptTimeLink(time: timestamp, offset: playbackOffset, playback: playback)
                } else {
                    Text(timestamp)
                        .font(MuesliTheme.font(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .textSelection(.enabled)
                }
            }
        }
    }

    /// A header exists only when the line names a speaker or a time.
    private var hasHeader: Bool {
        message.speaker != nil || message.timestamp != nil
    }

    /// The monogram follows the name the header shows, so a speaker who has been
    /// named shows initials instead of the raw label the saved transcript keeps.
    private var monogramName: String {
        guard let speaker = message.speaker else { return "" }
        return speakerNames?.displayName(for: speaker) ?? speaker
    }
}

// MARK: - 20. TRANSCRIPT PLAYBACK CHROME

/// A transcript clock time that plays the recording from that moment. The playback clock
/// publishes many times a second, so this small view owns the observation and the list
/// above it stays still.
private struct TranscriptTimeLink: View {
    let time: String
    let offset: TimeInterval
    @ObservedObject var playback: MeetingPlaybackModel

    var body: some View {
        if isInsideRecording {
            Button {
                playback.seek(toTime: offset)
                if !playback.isPlaying { playback.toggle() }
            } label: {
                label(plays: true)
                    .frame(minHeight: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Play from \(time)")
            .accessibilityLabel("Play from \(time)")
        } else {
            label(plays: false)
        }
    }

    private func label(plays: Bool) -> some View {
        Text(time)
            .font(MuesliTheme.font(size: 11, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(plays ? MuesliTheme.accentText : MuesliTheme.textSecondary)
    }

    /// A line past the end of the recording would only jump to that end, so it keeps plain
    /// time. A length the player has not reported yet cannot rule a line out.
    private var isInsideRecording: Bool {
        playback.duration <= 0 || offset <= playback.duration
    }
}

/// Tints the line being heard. Only this view reads the playback clock, which keeps the
/// tint on one row instead of rebuilding every row on each tick.
private struct TranscriptActiveLineBackground: View {
    @ObservedObject var playback: MeetingPlaybackModel
    let lines: [(id: Int, offset: TimeInterval)]
    let lineID: Int
    /// A find match or a citation already painted this row, and its state outranks the
    /// line being heard.
    let keepsOwnBackground: Bool

    var body: some View {
        Rectangle().fill(tint)
    }

    private var tint: Color {
        guard !keepsOwnBackground, playback.isPlaying else { return .clear }
        return TranscriptPlayback.activeLineID(at: playback.currentTime, lines: lines) == lineID
            ? MuesliTheme.surfaceSelected
            : .clear
    }
}
