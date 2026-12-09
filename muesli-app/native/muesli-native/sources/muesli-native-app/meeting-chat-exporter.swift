// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Chat Exporter
// ───────────────────────────────────────────────────────────────
import AppKit
import MuesliCore

enum MeetingChatExporter {
    /// Clipboard content is just the response; provenance belongs to the full export.
    static func answerText(turn: MeetingChatTurn, useEditedDraft: Bool = false) -> String {
        var answer = MeetingChatClient.displayText(useEditedDraft ? turn.editableDraft ?? turn.originalAnswer ?? "" : turn.originalAnswer ?? "")
        for (index, source) in turn.citations.enumerated() {
            answer = answer.replacingOccurrences(of: "[[\(source.sourceKey)]]", with: "[\(index + 1)]")
        }
        return answer
    }
    static func clipboardText(turn: MeetingChatTurn, useEditedDraft: Bool = false) -> String {
        answerText(turn: turn, useEditedDraft: useEditedDraft).replacingOccurrences(of: "**", with: "")
    }
    /// Sources excerpts show names only while their passage is still in the meeting's transcript.
    static func markdown(turn: MeetingChatTurn, session: MeetingChatSession, useEditedDraft: Bool, databaseURL: URL? = nil, shownExcerpts: [String: String]? = nil) -> String {
        let answer = answerText(turn: turn, useEditedDraft: useEditedDraft)
        var parts = ["# \(session.title)", "", "**Question:** \(turn.question)", "**AI:** \(turn.provider) · \(turn.model)", ""]
        if let scopeLabel = turn.scopeLabel { parts += ["**Context:** " + scopeLabel, ""] }
        if useEditedDraft && turn.editableDraft != nil { parts += ["*Edited draft — source references belong to the original answer.*", ""] }
        parts += [answer, "", "## Sources", ""]
        let shown: [String: String]
        if let shownExcerpts { shown = shownExcerpts }
        else { shown = databaseURL.map { SpeakerNameCitationText.shownExcerpts(for: turn.citations, databaseURL: $0) } ?? [:] }
        for (index, source) in turn.citations.enumerated() {
            parts += ["[\(index + 1)] **\(source.title)** — \(source.startDate.formatted(date: .abbreviated, time: .shortened)) · \(source.kind.label)\(source.timestamp.map { " · \($0)" } ?? "")", ""]
            // Indented code prevents meeting text from becoming active Markdown links/images/HTML.
            parts += (shown[source.sourceKey] ?? source.excerpt).components(separatedBy: .newlines).map { "    " + $0 }
            parts.append("")
        }
        if let coverage = turn.coverage { parts += ["\(coverage.isPartialRecap ? "Partial recap. " : "")Evidence from \(coverage.evidenceMeetingCount) of \(coverage.eligibleMeetingCount) eligible saved meetings.", ""] }
        return parts.joined(separator: "\n")
    }
    static func plainText(turn: MeetingChatTurn, session: MeetingChatSession, useEditedDraft: Bool, databaseURL: URL? = nil) -> String {
        markdown(turn: turn, session: session, useEditedDraft: useEditedDraft, databaseURL: databaseURL).replacingOccurrences(of: "**", with: "")
    }
    @MainActor static func save(markdown: String, destination: URL?, pdf: Bool) throws {
        guard let destination else { return }
        if pdf { try MeetingExporter.writePDF(attributed: MeetingExporter.buildAttributedString(from: markdown), to: destination) }
        else { try markdown.write(to: destination, atomically: true, encoding: .utf8) }
    }
    /// The text export writes, with the names read off the main thread.
    @MainActor static func exportContent(turn: MeetingChatTurn, session: MeetingChatSession, useEditedDraft: Bool, databaseURL: URL?,
        readExcerpts: @escaping @Sendable ([MeetingChatCitation], URL) -> [String: String] = { SpeakerNameCitationText.shownExcerpts(for: $0, databaseURL: $1) }) async -> String {
        let citations = turn.citations
        let shown: [String: String]
        if let databaseURL {
            shown = await Task.detached(priority: .userInitiated) { readExcerpts(citations, databaseURL) }.value
        } else {
            shown = [:]
        }
        return markdown(turn: turn, session: session, useEditedDraft: useEditedDraft, databaseURL: databaseURL, shownExcerpts: shown)
    }
    @MainActor static func export(turn: MeetingChatTurn, session: MeetingChatSession, useEditedDraft: Bool, databaseURL: URL? = nil) {
        Task { @MainActor in
            let content = await exportContent(turn: turn, session: session, useEditedDraft: useEditedDraft, databaseURL: databaseURL)
            let panel = NSSavePanel(); panel.nameFieldStringValue = "Meeting answer.md"; panel.allowedContentTypes = [MeetingExporter.mdType]
            let picker = ExportFormatAccessory(panel: panel); panel.accessoryView = picker.view
            MeetingExporter.presentSavePanel(panel) { destination in
                do { try save(markdown: content, destination: destination, pdf: picker.selectedFormat == .pdf); ProductAnalytics.event(.chat, .result_action, fields: [.action: .export]); NSWorkspace.shared.open(destination) }
                catch { let alert = NSAlert(); alert.messageText = "Export failed"; alert.informativeText = error.localizedDescription; alert.runModal() }
            }
        }
    }
}
