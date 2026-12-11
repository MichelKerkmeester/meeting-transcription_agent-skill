// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Templates Manager View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import UniformTypeIdentifiers
import SwiftUI
import MuesliCore

// MARK: - 2. SKILL EDITOR DRAFT
struct SkillEditorDraft: Identifiable {
    let id = UUID()
    var editID: String?
    var name = ""
    var prompt = ""
    var icon = MeetingTemplates.customIconFallback
    var importNote: String?
}

// MARK: - 3. SKILL EDITOR DRAFT EXTENSION
extension SkillEditorDraft {
    init(importing url: URL) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: 65_537) ?? Data()
        guard data.count <= 65_536, let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "Skills", code: 1, userInfo: [NSLocalizedDescriptionKey: "Choose a UTF-8 Markdown file under 64 KB."])
        }
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        self.init(name: url.deletingPathExtension().lastPathComponent, prompt: text)
        if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") {
            if let line = lines[1..<end].first(where: { $0.hasPrefix("name:") }) {
                name = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\"'")))
            }
            prompt = lines.dropFirst(end + 1).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        importNote = "Imports the instructions only. Scripts, supporting files and external tools aren’t available in muesli."
    }
}

// MARK: - 4. MEETING TEMPLATES MANAGER VIEW
struct MeetingTemplatesManagerView: View {
    let appState: AppState
    let controller: MuesliController
    let onClose: () -> Void
    var initialDraft: SkillEditorDraft?
    var onSaved: ((String) -> Void)?
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize

    @State private var isCreatingTemplate = false
    @State private var editingTemplateID: String?
    @State private var draftTemplateName = ""
    @State private var draftTemplatePrompt = ""
    @State private var draftTemplateIcon = MeetingTemplates.customIconFallback
    @State private var showNameValidationError = false
    @State private var showPromptValidationError = false
    @State private var templateToDelete: CustomMeetingTemplate?
    @State private var transferMessage: String?
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: rem(4)) {
                    Text(initialDraft == nil ? "Manage Templates" : (initialDraft?.editID == nil ? "New skill" : "Edit skill"))
                        .font(MuesliTheme.title2())
                        .foregroundStyle(MuesliTheme.textPrimary)
                    Text(initialDraft?.importNote ?? "Available in Chat and meeting summaries.")
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textSecondary)
                }

                Spacer()

                HStack(spacing: MuesliTheme.spacing8) {
                    if initialDraft != nil {
                        actionButton("Cancel", systemImage: "xmark", action: onClose)
                    } else if isCreatingTemplate || editingTemplateID != nil {
                        actionButton("Cancel", systemImage: "xmark") {
                            resetTemplateEditor()
                        }
                    } else {
                        actionButton("Import", systemImage: "square.and.arrow.down") {
                            importTemplates()
                        }
                        actionButton("Export", systemImage: "square.and.arrow.up") {
                            exportTemplates()
                        }
                        actionButton("New template", systemImage: "plus") {
                            beginCreatingTemplate()
                        }
                    }

                    if initialDraft == nil {
                    actionButton("Done", systemImage: "checkmark") {
                        onClose()
                    }
                    .disabled(isEditingTemplateInProgress)
                    .help(isEditingTemplateInProgress ? "Finish or cancel template editing before closing." : "Close template manager")
                    }
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                    if !isEditingTemplateInProgress && initialDraft == nil {
                    if controller.customMeetingTemplates().isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: MuesliTheme.spacing8) {
                            ForEach(controller.customMeetingTemplates()) { template in
                                customTemplateRow(template)
                            }
                        }
                    }

                    }
                    if isCreatingTemplate || editingTemplateID != nil {
                        customTemplateEditor
                    }
                }
                .padding(.bottom, MuesliTheme.spacing4)
            }
            .alert(
                "Templates",
                isPresented: Binding(
                    get: { transferMessage != nil },
                    set: { if !$0 { transferMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    transferMessage = nil
                }
            } message: {
                Text(transferMessage ?? "")
            }
        }
        .padding(MuesliTheme.spacing24)
        .frame(minWidth: sheetMinimum.width, minHeight: sheetMinimum.height)
        .onAppear {
            if let initialDraft {
                editingTemplateID = initialDraft.editID
                isCreatingTemplate = initialDraft.editID == nil
                draftTemplateName = initialDraft.name
                draftTemplatePrompt = initialDraft.prompt
                draftTemplateIcon = initialDraft.icon
            }
        }
        .background(MuesliTheme.backgroundBase)
        .alert(
            "Delete \"\(templateToDelete?.name ?? "")\"?",
            isPresented: Binding(
                get: { templateToDelete != nil },
                set: { if !$0 { templateToDelete = nil } }
            )
        ) {
            Button("Cancel", role: .cancel) {
                templateToDelete = nil
            }
            Button("Delete", role: .destructive) {
                guard let template = templateToDelete else { return }
                controller.deleteCustomMeetingTemplate(id: template.id)
                if editingTemplateID == template.id {
                    resetTemplateEditor()
                }
                templateToDelete = nil
            }
        } message: {
            Text("This template will be permanently removed. Existing meetings will keep their saved template snapshot.")
        }
    }

    /// The sheet's minimum grows with the zoom as a window's does, but stays inside the window that
    /// presents it, falling back to the screen when there is none. The bases are in unzoomed points.
    private var sheetMinimum: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(
            base: CGSize(width: initialDraft == nil ? 760 : 480, height: initialDraft == nil ? 520 : 420),
            factor: MuesliTheme.zoom.factor,
            screen: NSScreen.main?.visibleFrame.size,
            presenting: presentingContentSize)
    }

    @ViewBuilder
    private var emptyState: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            Image(systemName: MeetingTemplates.customIconFallback)
                .font(.system(size: rem(11)))
                .foregroundStyle(MuesliTheme.textTertiary)
            Text("No custom templates yet.")
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textTertiary)
        }
        .padding(.horizontal, MuesliTheme.spacing12)
        .padding(.vertical, rem(8))
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func customTemplateRow(_ template: CustomMeetingTemplate) -> some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            HStack(alignment: .top, spacing: MuesliTheme.spacing12) {
                VStack(alignment: .leading, spacing: rem(4)) {
                    HStack(spacing: rem(6)) {
                        Image(systemName: template.icon)
                            .font(.system(size: rem(10)))
                            .foregroundStyle(MuesliTheme.accentText)
                        Text(template.name)
                            .font(MuesliTheme.captionMedium())
                            .foregroundStyle(MuesliTheme.textPrimary)
                    }
                    Text(template.prompt)
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
                HStack(spacing: MuesliTheme.spacing8) {
                    actionButton("Edit", systemImage: "pencil") {
                        beginEditingTemplate(template)
                    }
                    actionButton("Delete", systemImage: "trash", role: .destructive) {
                        templateToDelete = template
                    }
                }
            }
        }
        .padding(MuesliTheme.spacing12)
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var customTemplateEditor: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            if initialDraft == nil { Text(isCreatingTemplate ? "New template" : "Edit template")
                .font(MuesliTheme.captionMedium())
                .foregroundStyle(MuesliTheme.textPrimary)

            }
            VStack(alignment: .leading, spacing: rem(6)) {
                Text("Name")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                TextField("", text: $draftTemplateName)
                    .textFieldStyle(.plain)
                    .focused($nameFocused)
                    .muesliField("Customer follow-up", value: draftTemplateName, isFocused: nameFocused,
                                  isInvalid: showNameValidationError, accessibilityLabel: "Template name")
                    .onChange(of: draftTemplateName) { _, newValue in
                        if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            showNameValidationError = false
                        }
                    }
                if showNameValidationError {
                    Text("Enter a template name.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.destructiveText)
                }
            }

            DisclosureGroup("Icon") { customIconPicker }
                .font(MuesliTheme.caption())

            VStack(alignment: .leading, spacing: rem(6)) {
                Text("Prompt")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                TextEditor(text: $draftTemplatePrompt)
                    .font(MuesliTheme.font(size: 12))
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: rem(140))
                    .padding(MuesliTheme.spacing8)
                    .background(MuesliTheme.backgroundBase)
                    .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                    .overlay(
                        RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                            .strokeBorder(
                                showPromptValidationError ? MuesliTheme.recording.opacity(MuesliTheme.opacityHeavy) : MuesliTheme.surfaceBorder,
                                lineWidth: 1
                            )
                    )
                    .onChange(of: draftTemplatePrompt) { _, newValue in
                        if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            showPromptValidationError = false
                        }
                    }
                if showPromptValidationError {
                    Text("Enter the prompt instructions for this template.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.destructiveText)
                }
            }

            HStack {
                Spacer()
                actionButton(
                    initialDraft != nil ? "Save" : (isCreatingTemplate ? "Create template" : "Save changes"),
                    systemImage: isCreatingTemplate ? "plus.circle" : "checkmark.circle"
                ) {
                    saveTemplateEditor()
                }
            }
        }
        .padding(MuesliTheme.spacing12)
        .background(MuesliTheme.surfacePrimary.opacity(MuesliTheme.opacityMedium))
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }

    private func beginCreatingTemplate() {
        isCreatingTemplate = true
        editingTemplateID = nil
        draftTemplateName = ""
        draftTemplatePrompt = ""
        draftTemplateIcon = MeetingTemplates.customIconFallback
        clearValidationErrors()
    }

    private func beginEditingTemplate(_ template: CustomMeetingTemplate) {
        isCreatingTemplate = false
        editingTemplateID = template.id
        draftTemplateName = template.name
        draftTemplatePrompt = template.prompt
        draftTemplateIcon = MeetingTemplates.normalizedCustomIcon(named: template.icon)
        clearValidationErrors()
    }

    private func resetTemplateEditor() {
        isCreatingTemplate = false
        editingTemplateID = nil
        draftTemplateName = ""
        draftTemplatePrompt = ""
        draftTemplateIcon = MeetingTemplates.customIconFallback
        clearValidationErrors()
    }

    private func saveTemplateEditor() {
        let trimmedName = draftTemplateName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrompt = draftTemplatePrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        showNameValidationError = trimmedName.isEmpty
        showPromptValidationError = trimmedPrompt.isEmpty
        guard !trimmedName.isEmpty, !trimmedPrompt.isEmpty else { return }

        if let editingTemplateID {
            controller.updateCustomMeetingTemplate(
                id: editingTemplateID,
                name: trimmedName,
                prompt: trimmedPrompt,
                icon: draftTemplateIcon
            )
            onSaved?(editingTemplateID)
        } else {
            let createdID = controller.createCustomMeetingTemplate(
                name: trimmedName,
                prompt: trimmedPrompt,
                icon: draftTemplateIcon
            )
            if let createdID { onSaved?(createdID) }
        }
        resetTemplateEditor()
    }

    private var isEditingTemplateInProgress: Bool {
        isCreatingTemplate || editingTemplateID != nil
    }

    private func clearValidationErrors() {
        showNameValidationError = false
        showPromptValidationError = false
    }

    @ViewBuilder
    private var customIconPicker: some View {
        let columns = [
            GridItem(.adaptive(minimum: rem(36), maximum: rem(36)), spacing: rem(6))
        ]

        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            HStack(spacing: MuesliTheme.spacing8) {
                Image(systemName: draftTemplateIcon)
                    .font(.system(size: rem(13), weight: .medium))
                    .foregroundStyle(MuesliTheme.accentText)
                    .frame(width: rem(24), height: rem(24))
                    .background(MuesliTheme.accentSubtle)
                    .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                Text(selectedIconLabel)
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: rem(6)) {
                ForEach(MeetingTemplates.customIconOptions) { icon in
                    Button {
                        draftTemplateIcon = icon.symbolName
                    } label: {
                        Image(systemName: icon.symbolName)
                            .font(.system(size: rem(14), weight: .medium))
                            .foregroundStyle(
                                draftTemplateIcon == icon.symbolName
                                    ? MuesliTheme.accentText
                                    : MuesliTheme.textSecondary
                            )
                            .frame(maxWidth: .infinity, minHeight: rem(28))
                            .background(
                                RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                                    .fill(
                                        draftTemplateIcon == icon.symbolName
                                            ? MuesliTheme.accent.opacity(MuesliTheme.opacitySubtle)
                                            : MuesliTheme.backgroundRaised
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                                    .strokeBorder(
                                        draftTemplateIcon == icon.symbolName
                                            ? MuesliTheme.accent.opacity(MuesliTheme.opacityMedium)
                                            : MuesliTheme.surfaceBorder,
                                        lineWidth: 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(icon.label)
                    .accessibilityLabel(icon.label)
                    .accessibilityAddTraits(draftTemplateIcon == icon.symbolName ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var selectedIconLabel: String {
        MeetingTemplates.customIconOptions.first(where: { $0.symbolName == draftTemplateIcon })?.label ?? "Custom"
    }

    private func importTemplates() {
        let panel = NSOpenPanel()
        panel.title = "Import muesli Templates"
        panel.message = "Choose a JSON template file"
        panel.prompt = "Import"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canCreateDirectories = false

        presentFilePanel(panel) { url in
            controller.importTemplates(from: url) { message in
                transferMessage = message
            }
        }
    }

    private func exportTemplates() {
        let panel = NSSavePanel()
        panel.title = "Export muesli Templates"
        panel.prompt = "Export"
        panel.nameFieldStringValue = "muesli-templates.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true

        presentFilePanel(panel) { url in
            controller.exportTemplates(to: url) { message in
                transferMessage = message
            }
        }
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

    @ViewBuilder
    private func actionButton(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        let isDestructive = role == .destructive
        Button(action: action) {
            HStack(spacing: rem(6)) {
                Image(systemName: systemImage)
                    .font(.system(size: rem(11), weight: .semibold))
                Text(title)
                    .font(MuesliTheme.font(size: 13, weight: .medium))
            }
            .padding(.horizontal, MuesliTheme.spacing12)
            .padding(.vertical, rem(6))
        }
        .buttonStyle(.muesli(isDestructive ? .destructiveTinted : .secondary))
    }
}
