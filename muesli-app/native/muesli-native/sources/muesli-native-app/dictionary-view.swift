// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import MuesliCore
import UniformTypeIdentifiers

// MARK: - 2. DICTIONARY ROW METRICS
private enum DictionaryRowMetrics {
    static var arrowWidth: CGFloat { rem(14) }
    static var thresholdWidth: CGFloat { rem(76) }
    static var actionButtonSize: CGFloat { rem(28) }
    static var actionsWidth: CGFloat { actionButtonSize * 2 + MuesliTheme.spacing8 }
    static let suggestionPageSize = 10
    /// The page reads as one column: past this width extra space becomes margin, so a row's
    /// fields, threshold and actions stay within one glance instead of spreading apart.
    static var contentWidth: CGFloat { rem(960) }
    static var compactControlHeight: CGFloat { rem(28) }
}

// MARK: - 3. DICTIONARY VIEW
struct DictionaryView: View {
    let appState: AppState
    let controller: MuesliController

    @State private var isAdding = false
    @State private var newWord = ""
    @State private var newReplacement = ""
    @State private var newThreshold = 0.85
    @State private var isShowingAccessibilityPrompt = false
    @State private var suggestionPage = 0
    @ObservedObject private var browser = DictionaryBrowserState.shared
    @State private var selection: Set<UUID> = []
    @State private var isConfirmingBulkDelete = false
    @FocusState private var isNewWordFocused: Bool
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
                header
                section("Suggestions") { suggestionCard }
                section("Words") { wordList }
            }
            .frame(maxWidth: DictionaryRowMetrics.contentWidth, alignment: .leading)
            .padding(.horizontal, MuesliTheme.pageInset)
            .padding(.top, MuesliTheme.pageTop)
            .padding(.bottom, MuesliTheme.spacing32)
            .frame(maxWidth: .infinity)
        }
        .background(MuesliTheme.backgroundBase)
        .onAppear {
            controller.reconcilePendingDictionaryCorrectionAccessibilityEnable()
        }
        .alert("Enable Accessibility?", isPresented: $isShowingAccessibilityPrompt) {
            Button("Cancel", role: .cancel) {
                controller.cancelDictionaryCorrectionAccessibilityEnableRequest()
            }
            Button("Enable") {
                controller.requestDictionaryCorrectionAccessibilityEnable()
            }
        } message: {
            Text("Dictionary suggestions briefly read focused app text via Accessibility after dictation. Grant access, then relaunch muesli to turn suggestions on.")
        }
        .alert(
            "Dictionary",
            isPresented: Binding(
                get: { appState.dictionaryFileMessage != nil },
                set: { if !$0 { appState.dictionaryFileMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { appState.dictionaryFileMessage = nil }
        } message: {
            Text(appState.dictionaryFileMessage ?? "")
        }
        .confirmationDialog(
            DictionaryBrowser.deleteTitle(count: shownSelection.count),
            isPresented: $isConfirmingBulkDelete
        ) {
            Button("Delete", role: .destructive) {
                controller.removeCustomWords(ids: shownSelection)
                selection = []
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the selected words from the dictionary. Export the dictionary first to keep a copy.")
        }
    }

    private var shownWords: [CustomWord] {
        DictionaryBrowser.visible(appState.config.customWords, query: browser.query)
    }

    private var shownSelection: Set<UUID> {
        guard !selection.isEmpty else { return [] }
        return DictionaryBrowser.effectiveSelection(selection, visible: shownWords)
    }

    private func toggleSelection(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            HStack(spacing: MuesliTheme.spacing8) {
                Text("Dictionary")
                    .font(MuesliTheme.title1())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .fixedSize()
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: MuesliTheme.spacing16)
                Button {
                    importDictionary()
                } label: {
                    compactLabel("Import", systemImage: "square.and.arrow.down", busy: appState.dictionaryFileOperation == .importing)
                }
                .buttonStyle(.muesli(.secondary))
                .disabled(appState.dictionaryFileOperation != nil)
                .help("Import dictionary entries from a JSON file")
                Button {
                    exportDictionary()
                } label: {
                    compactLabel("Export", systemImage: "square.and.arrow.up", busy: appState.dictionaryFileOperation == .exporting)
                }
                .buttonStyle(.muesli(.secondary))
                .disabled(appState.dictionaryFileOperation != nil)
                .help("Export the current dictionary as JSON")
                addNewButton
            }
            Text("Add custom words for names, brands, and domain terms, and tune how aggressively each entry should fuzzy-match transcription errors.")
                .font(MuesliTheme.body())
                .foregroundStyle(MuesliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var addNewButton: some View {
        Button(action: startAdding) {
            compactLabel("Add new", systemImage: "plus")
        }
        .buttonStyle(DictionaryPrimaryButtonStyle())
    }

    private func startAdding() {
        isAdding = true
        newWord = ""
        newReplacement = ""
        newThreshold = 0.85
    }

    private func compactLabel(_ title: String, systemImage: String, busy: Bool = false) -> some View {
        HStack(spacing: rem(6)) {
            if busy {
                ProgressView().controlSize(MuesliTheme.controlSize(.mini))
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: rem(11), weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(title)
        }
        .font(MuesliTheme.font(size: 12, weight: .medium))
        .padding(.horizontal, MuesliTheme.spacing12)
        .frame(height: DictionaryRowMetrics.compactControlHeight)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: title)
            content()
        }
    }

    private func handleDictionaryCorrectionPromptsToggle(_ enabled: Bool) {
        if controller.setDictionaryCorrectionPromptsFromToggle(enabled) == .needsAccessibilityPermission {
            isShowingAccessibilityPrompt = true
        }
    }

    private func importDictionary() {
        let panel = NSOpenPanel()
        panel.title = "Import muesli Dictionary"
        panel.message = "Choose a JSON dictionary file"
        panel.prompt = "Import"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canCreateDirectories = false

        presentFilePanel(panel) { url in controller.importDictionary(from: url) }
    }

    private func exportDictionary() {
        let panel = NSSavePanel()
        panel.title = "Export muesli Dictionary"
        panel.prompt = "Export"
        panel.nameFieldStringValue = "muesli-dictionary.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true

        presentFilePanel(panel) { url in controller.exportDictionary(to: url) }
    }

    private func presentFilePanel(_ panel: NSSavePanel, onPick: @escaping (URL) -> Void) {
        NSApp.activate()
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            panel.beginSheetModal(for: window) { response in
                guard response == .OK, let url = panel.url else { return }
                onPick(url)
            }
        } else {
            panel.begin { response in
                guard response == .OK, let url = panel.url else { return }
                onPick(url)
            }
        }
    }

    private var suggestionCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: MuesliTheme.spacing16) {
                VStack(alignment: .leading, spacing: rem(2)) {
                    Text("Dictionary suggestions")
                        .font(MuesliTheme.body())
                        .foregroundStyle(MuesliTheme.textPrimary)
                    Text("Briefly reads focused app text after dictation to detect corrections.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                Toggle(
                    "Dictionary suggestions",
                    isOn: Binding(
                        get: { appState.config.enableDictionaryCorrectionPrompts },
                        set: { handleDictionaryCorrectionPromptsToggle($0) }
                    )
                )
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(MuesliTheme.toggleAccent)
                .accessibilityHint("Briefly reads focused app text after dictation to detect corrections.")
                .featureTourTarget(.dictionarySuggestions)
            }
            .padding(MuesliTheme.spacing16)

            if !appState.config.dictionarySuggestions.isEmpty {
                suggestionList
            }
        }
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    private var suggestionList: some View {
        VStack(spacing: 0) {
            Divider().background(MuesliTheme.surfaceBorder)

            HStack {
                VStack(alignment: .leading, spacing: rem(2)) {
                    Text("Suggested Corrections")
                        .font(MuesliTheme.headline())
                        .foregroundStyle(MuesliTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Corrections muesli noticed by briefly reading focused app text after dictation.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, MuesliTheme.spacing16)
            .padding(.top, MuesliTheme.spacing16)
            .padding(.bottom, MuesliTheme.spacing8)

            ForEach(Array(visibleDictionarySuggestions.enumerated()), id: \.element.id) { index, suggestion in
                if index > 0 {
                    Divider().background(MuesliTheme.surfaceBorder)
                        .padding(.horizontal, MuesliTheme.spacing16)
                }
                DictionarySuggestionRow(suggestion: suggestion, controller: controller)
            }

            if suggestionPageCount > 1 {
                Divider().background(MuesliTheme.surfaceBorder)
                suggestionPaginationControls
            }
        }
        .padding(.bottom, MuesliTheme.spacing8)
    }

    private var visibleDictionarySuggestions: [DictionarySuggestion] {
        let suggestions = appState.config.dictionarySuggestions
        guard !suggestions.isEmpty else { return [] }
        let startIndex = boundedSuggestionPage * DictionaryRowMetrics.suggestionPageSize
        let endIndex = min(startIndex + DictionaryRowMetrics.suggestionPageSize, suggestions.count)
        return Array(suggestions[startIndex..<endIndex])
    }

    private var suggestionPageCount: Int {
        let count = appState.config.dictionarySuggestions.count
        guard count > 0 else { return 0 }
        return (count + DictionaryRowMetrics.suggestionPageSize - 1) / DictionaryRowMetrics.suggestionPageSize
    }

    private var boundedSuggestionPage: Int {
        min(max(suggestionPage, 0), max(suggestionPageCount - 1, 0))
    }

    private var suggestionRangeText: String {
        let count = appState.config.dictionarySuggestions.count
        guard count > 0 else { return "" }
        let start = boundedSuggestionPage * DictionaryRowMetrics.suggestionPageSize + 1
        let end = min(start + DictionaryRowMetrics.suggestionPageSize - 1, count)
        return "\(start)-\(end) of \(count)"
    }

    private var suggestionPaginationControls: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            Text(suggestionRangeText)
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textTertiary)

            Spacer()

            DictionaryIconButton(
                systemName: "chevron.left",
                label: "Previous suggestions",
                tint: MuesliTheme.textSecondary,
                isDisabled: boundedSuggestionPage == 0
            ) {
                suggestionPage = max(boundedSuggestionPage - 1, 0)
            }

            DictionaryIconButton(
                systemName: "chevron.right",
                label: "Next suggestions",
                tint: MuesliTheme.textSecondary,
                isDisabled: boundedSuggestionPage >= suggestionPageCount - 1
            ) {
                suggestionPage = min(boundedSuggestionPage + 1, max(suggestionPageCount - 1, 0))
            }
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private var wordList: some View {
        let words = appState.config.customWords
        let shown = shownWords
        let chosen = DictionaryBrowser.effectiveSelection(selection, visible: shown)
        let tagCounts = DictionaryBrowser.tagCounts(in: words)
        let allTags = tagCounts.map(\.tag)
        return VStack(spacing: 0) {
            if !words.isEmpty {
                DictionaryBrowserBar(
                    query: $browser.query,
                    tagCounts: tagCounts,
                    visibleCount: shown.count,
                    totalCount: words.count,
                    selectedCount: chosen.count,
                    onAddTagToSelection: { controller.addTag($0, toCustomWords: chosen) },
                    onDeleteSelection: { isConfirmingBulkDelete = true },
                    onClearSelection: { selection = [] }
                )
                Divider().background(MuesliTheme.surfaceBorder)
            }
            if !words.isEmpty || isAdding {
                columnHeader(shown: shown, chosen: chosen)
                Divider().background(MuesliTheme.surfaceBorder)
            }

            if isAdding {
                addWordRow
                Divider().background(MuesliTheme.surfaceBorder)
            }

            if words.isEmpty && !isAdding {
                emptyState
            } else if shown.isEmpty && !isAdding {
                DictionaryFilterEmptyState { browser.query.clearFilters() }
            } else {
                ForEach(shown) { word in
                    DictionaryWordEditorRow(
                        word: word,
                        controller: controller,
                        allTags: allTags,
                        isSelected: chosen.contains(word.id),
                        onToggleSelection: { toggleSelection(word.id) }
                    )
                    Divider().background(MuesliTheme.surfaceBorder)
                }
            }
        }
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    private var emptyState: some View {
        VStack(spacing: MuesliTheme.spacing16) {
            Image(systemName: "character.book.closed")
                .font(.system(size: rem(18), weight: .medium))
                .foregroundStyle(MuesliTheme.textSecondary)
                .frame(width: rem(40), height: rem(40))
                .background(MuesliTheme.surfacePrimary)
                .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                .accessibilityHidden(true)
            VStack(spacing: MuesliTheme.spacing4) {
                Text("No custom words yet")
                    .font(MuesliTheme.headline())
                    .foregroundStyle(MuesliTheme.textPrimary)
                Text("Add words that transcription frequently gets wrong")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Button(action: startAdding) {
                compactLabel("Add new", systemImage: "plus")
            }
            .buttonStyle(.muesli(.secondary))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, MuesliTheme.spacing32)
        .padding(.vertical, MuesliTheme.spacing32 + MuesliTheme.spacing16)
    }

    private func columnHeader(shown: [CustomWord], chosen: Set<UUID>) -> some View {
        HStack(spacing: MuesliTheme.spacing8) {
            DictionarySelectionToggle(
                isOn: !shown.isEmpty && chosen.count == shown.count,
                label: "Select all shown words"
            ) {
                selection = chosen.count == shown.count ? [] : Set(shown.map(\.id))
            }
            .disabled(shown.isEmpty)
            // The fixed columns can take the whole width when the card is narrow; a floor keeps
            // these labels from collapsing to zero width and stacking one letter per line.
            Text("Word")
                .frame(minWidth: rem(32), maxWidth: .infinity, alignment: .leading)
            Color.clear
                .frame(width: DictionaryRowMetrics.arrowWidth)
            Text("Replace with")
                .frame(minWidth: rem(32), maxWidth: .infinity, alignment: .leading)
            Text("Threshold")
                .frame(width: DictionaryRowMetrics.thresholdWidth, alignment: .leading)
            Text("Tags")
                .frame(width: DictionaryBrowserMetrics.tagsWidth, alignment: .leading)
            Color.clear
                .frame(width: DictionaryRowMetrics.actionsWidth)
        }
        .font(MuesliTheme.caption())
        .foregroundStyle(MuesliTheme.textTertiary)
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private var addWordRow: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            Color.clear.frame(width: DictionaryBrowserMetrics.selectionWidth)
            TextField("Word", text: $newWord)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: .infinity)
                .focused($isNewWordFocused)
                .onSubmit(commitNewWord)
            Image(systemName: "arrow.right")
                .font(.system(size: rem(10), weight: .semibold))
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: DictionaryRowMetrics.arrowWidth)
                .accessibilityHidden(true)
            TextField("Replace with", text: $newReplacement)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: .infinity)
                .onSubmit(commitNewWord)
            ThresholdEditor(value: $newThreshold)
            Color.clear.frame(width: DictionaryBrowserMetrics.tagsWidth)
            DictionaryIconButton(
                systemName: "checkmark",
                label: "Add word",
                tint: MuesliTheme.accentText,
                isDisabled: newWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                action: commitNewWord
            )
            DictionaryIconButton(
                systemName: "xmark",
                label: "Cancel",
                tint: MuesliTheme.textSecondary,
                action: cancelAdding
            )
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing12)
        .background(MuesliTheme.accentSubtle)
        .onExitCommand(perform: cancelAdding)
        .onAppear {
            // The field exists only after this row is inserted, so focus waits one turn.
            DispatchQueue.main.async { isNewWordFocused = true }
        }
    }

    private func commitNewWord() {
        let trimmedWord = newWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedWord.isEmpty else { return }
        let replacement = newReplacement.trimmingCharacters(in: .whitespacesAndNewlines)
        controller.addCustomWord(
            CustomWord(
                word: trimmedWord,
                replacement: replacement.isEmpty ? nil : replacement,
                matchingThreshold: newThreshold,
                addedAt: Date()
            )
        )
        browser.query.clearFilters()
        cancelAdding()
    }

    private func cancelAdding() {
        isAdding = false
        newWord = ""
        newReplacement = ""
        newThreshold = 0.85
    }
}

// MARK: - 4. DICTIONARY SUGGESTION ROW
private struct DictionarySuggestionRow: View {
    let suggestion: DictionarySuggestion
    let controller: MuesliController

    var body: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            VStack(alignment: .leading, spacing: rem(3)) {
                HStack(spacing: MuesliTheme.spacing8) {
                    Text(suggestion.observed)
                        .font(MuesliTheme.body())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .lineLimit(1)
                    Image(systemName: "arrow.right")
                        .font(.system(size: rem(10), weight: .semibold))
                        .foregroundStyle(MuesliTheme.textTertiary)
                        .accessibilityLabel("becomes")
                    Text(suggestion.replacement)
                        .font(MuesliTheme.font(size: 14, weight: .semibold))
                        .foregroundStyle(MuesliTheme.textPrimary)
                        .lineLimit(1)
                }
                Text(detailText)
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: MuesliTheme.spacing16)
            Button {
                controller.acceptDictionarySuggestion(id: suggestion.id)
            } label: {
                suggestionActionLabel("Add", systemImage: "checkmark")
            }
            .buttonStyle(.muesli(.tinted))
            .help("Add correction")
            .accessibilityLabel("Add correction")
            Button {
                controller.dismissDictionarySuggestion(id: suggestion.id)
            } label: {
                suggestionActionLabel("Dismiss", systemImage: "xmark")
            }
            .buttonStyle(.muesli(.secondary))
            .help("Dismiss correction")
            .accessibilityLabel("Dismiss correction")
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing12)
    }

    private func suggestionActionLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: rem(6)) {
            Image(systemName: systemImage)
                .font(.system(size: rem(10), weight: .bold))
            Text(title)
        }
        .font(MuesliTheme.font(size: 12, weight: .medium))
        .padding(.horizontal, MuesliTheme.spacing12)
        .frame(height: DictionaryRowMetrics.compactControlHeight)
    }

    private var detailText: String {
        var parts = ["Seen \(suggestion.occurrenceCount)x"]
        if !suggestion.appDisplayName.isEmpty {
            parts.append(suggestion.appDisplayName)
        }
        return parts.joined(separator: " | ")
    }
}

// MARK: - 5. DICTIONARY WORD EDITOR ROW
private struct DictionaryWordEditorRow: View {
    let word: CustomWord
    let controller: MuesliController
    let allTags: [String]
    let isSelected: Bool
    let onToggleSelection: () -> Void

    @State private var draftWord: String
    @State private var draftReplacement: String
    @State private var draftThreshold: Double

    init(word: CustomWord, controller: MuesliController, allTags: [String], isSelected: Bool, onToggleSelection: @escaping () -> Void) {
        self.word = word
        self.controller = controller
        self.allTags = allTags
        self.isSelected = isSelected
        self.onToggleSelection = onToggleSelection
        _draftWord = State(initialValue: word.word)
        _draftReplacement = State(initialValue: word.replacement ?? "")
        _draftThreshold = State(initialValue: word.matchingThreshold)
    }

    private var trimmedWord: String {
        draftWord.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedReplacement: String {
        draftReplacement.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasChanges: Bool {
        trimmedWord != word.word
            || (trimmedReplacement.isEmpty ? nil : trimmedReplacement) != word.replacement
            || abs(draftThreshold - word.matchingThreshold) > 0.001
    }

    var body: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            DictionarySelectionToggle(isOn: isSelected, label: "Select \(word.word)", action: onToggleSelection)
            TextField("Word", text: $draftWord)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: .infinity)
                .onSubmit(save)
            Image(systemName: "arrow.right")
                .font(.system(size: rem(10), weight: .semibold))
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: DictionaryRowMetrics.arrowWidth)
                .accessibilityHidden(true)
            TextField("Replace with", text: $draftReplacement)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: .infinity)
                .onSubmit(save)
            ThresholdEditor(value: $draftThreshold)
            DictionaryTagsCell(
                tags: word.tags,
                allTags: allTags,
                onAdd: { controller.addTag($0, toCustomWords: [word.id]) },
                onRemove: { controller.removeTag($0, fromCustomWords: [word.id]) }
            )
            DictionaryIconButton(
                systemName: "checkmark",
                label: "Save word",
                tint: canSave ? MuesliTheme.accentText : MuesliTheme.textTertiary,
                isDisabled: !canSave,
                action: save
            )
            // Neutral at rest: a red glyph on every row would make delete the loudest thing in a
            // long list. The trash shape carries the meaning.
            DictionaryIconButton(
                systemName: "trash",
                label: "Delete word",
                tint: MuesliTheme.textSecondary,
                weight: .regular
            ) {
                controller.removeCustomWord(id: word.id)
            }
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private var canSave: Bool {
        !trimmedWord.isEmpty && hasChanges
    }

    private func save() {
        guard canSave else { return }
        controller.updateCustomWord(
            CustomWord(
                id: word.id,
                word: trimmedWord,
                replacement: trimmedReplacement.isEmpty ? nil : trimmedReplacement,
                matchingThreshold: draftThreshold,
                addedAt: word.addedAt,
                tags: word.tags
            )
        )
    }
}

// MARK: - 6. THRESHOLD EDITOR
private struct ThresholdEditor: View {
    @Binding var value: Double

    @State private var isPresented = false
    @State private var draftPercent = ""

    private static let bounds = CustomWord.thresholdRange
    private static let sliderTint = Color.adaptive(dark: 0xFFFFFF, light: 0x000000)

    var body: some View {
        Button {
            draftPercent = Self.percentString(for: value)
            isPresented = true
        } label: {
            HStack(spacing: rem(3)) {
                Text(Self.label(for: value))
                Image(systemName: "chevron.down")
                    .font(.system(size: rem(8), weight: .semibold))
            }
                .font(.system(size: rem(11), weight: .medium, design: .monospaced))
                .foregroundStyle(MuesliTheme.textSecondary)
                .padding(.horizontal, rem(8))
                .frame(minHeight: rem(28))
        }
        .buttonStyle(.muesli(.secondary))
        .frame(width: DictionaryRowMetrics.thresholdWidth, alignment: .leading)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            thresholdPopover
        }
        .help("Matching threshold")
        .accessibilityLabel("Matching threshold")
        .accessibilityValue(Self.label(for: value))
    }

    private static func label(for value: Double) -> String {
        "\(Int(round(value * 100)))%"
    }

    private static func percentString(for value: Double) -> String {
        "\(Int(round(clamp(value) * 100)))"
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, bounds.lowerBound), bounds.upperBound)
    }

    private var thresholdPopover: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            HStack {
                Text("Threshold")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textTertiary)
                Spacer()
                HStack(spacing: rem(4)) {
                    TextField("85", text: $draftPercent)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: rem(12), weight: .medium, design: .monospaced))
                        .frame(width: rem(48))
                        .onSubmit(commitDraftPercent)
                    Text("%")
                        .font(MuesliTheme.font(size: 12, weight: .medium))
                        .foregroundStyle(MuesliTheme.textSecondary)
                }
            }

            ThresholdSlider(
                value: Binding(
                    get: { Self.clamp(value) },
                    set: { newValue in
                        value = Self.clamp(newValue)
                        draftPercent = Self.percentString(for: value)
                    }
                ),
                bounds: Self.bounds,
                tint: Self.sliderTint
            )

            HStack {
                Text("70%")
                Spacer()
                Text("\(Int(round(CustomWord.thresholdRange.upperBound * 100)))%")
            }
            .font(.system(size: rem(10), weight: .medium, design: .monospaced))
            .foregroundStyle(MuesliTheme.textTertiary)
        }
        .padding(MuesliTheme.spacing16)
        .frame(width: rem(240))
        .onAppear {
            draftPercent = Self.percentString(for: value)
        }
        .onChange(of: value) { _, newValue in
            draftPercent = Self.percentString(for: newValue)
        }
    }

    private func commitDraftPercent() {
        let normalized = draftPercent.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "%", with: "")
        guard let percent = Double(normalized) else {
            draftPercent = Self.percentString(for: value)
            return
        }
        value = Self.clamp(percent / 100)
        draftPercent = Self.percentString(for: value)
    }
}

// MARK: - 7. THRESHOLD SLIDER
private struct ThresholdSlider: View {
    @Binding var value: Double

    let bounds: ClosedRange<Double>
    let tint: Color

    private var trackHeight: CGFloat { rem(6) }
    private var thumbSize: CGFloat { rem(18) }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let progress = progress(for: value)
            let thumbX = progress * width

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(MuesliTheme.surfacePrimary)
                    .frame(height: trackHeight)

                Capsule()
                    .fill(tint)
                    .frame(width: max(thumbX, thumbSize / 2), height: trackHeight)

                Circle()
                    .fill(tint)
                    .frame(width: thumbSize, height: thumbSize)
                    .offset(x: min(max(thumbX - thumbSize / 2, 0), width - thumbSize))
                    .shadow(color: .black.opacity(0.18), radius: rem(2), x: 0, y: rem(1))
            }
            .frame(height: thumbSize)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        updateValue(locationX: gesture.location.x, width: width)
                    }
            )
        }
        .frame(height: thumbSize)
        .accessibilityElement()
        .accessibilityLabel("Matching threshold")
        .accessibilityValue("\(Int(round(value * 100)))%")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                value = clamped(value + 0.01)
            case .decrement:
                value = clamped(value - 0.01)
            @unknown default:
                break
            }
        }
    }

    private func progress(for value: Double) -> CGFloat {
        CGFloat((clamped(value) - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound))
    }

    private func updateValue(locationX: CGFloat, width: CGFloat) {
        let progress = min(max(Double(locationX / width), 0), 1)
        let rawValue = bounds.lowerBound + progress * (bounds.upperBound - bounds.lowerBound)
        value = clamped((rawValue * 100).rounded() / 100)
    }

    private func clamped(_ value: Double) -> Double {
        min(max(value, bounds.lowerBound), bounds.upperBound)
    }
}

// MARK: - 8. DICTIONARY ICON BUTTON
private struct DictionaryIconButton: View {
    let systemName: String
    let label: String
    let tint: Color
    var weight: Font.Weight = .bold
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: rem(11), weight: weight))
                .foregroundStyle(tint)
                .frame(
                    width: DictionaryRowMetrics.actionButtonSize,
                    height: DictionaryRowMetrics.actionButtonSize
                )
        }
        .buttonStyle(.muesli(.quiet))
        .disabled(isDisabled)
        .help(label)
        .accessibilityLabel(label)
    }
}

// MARK: - 9. DICTIONARY PRIMARY BUTTON STYLE
/// The page's one primary action. Dark appearances use the app's primary fill, a light blue with a
/// dark label. In Light that fill is a deep blue that only a white label clears 4.5:1 on, so the
/// action takes the tinted kind there instead: a light blue fill with a dark blue label.
private struct DictionaryPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        DictionaryPrimaryButtonChrome(configuration: configuration)
    }
}

private struct DictionaryPrimaryButtonChrome: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        MuesliButtonStyle(kind: colorScheme == .dark ? .primary : .tinted)
            .makeBody(configuration: configuration)
    }
}
