// ───────────────────────────────────────────────────────────────
// MODULE: Markdown Rich Text Editor
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI

// MARK: - 2. NS ATTRIBUTED STRING KEY EXTENSION
private extension NSAttributedString.Key {
    static let muesliMarkdownStrong = NSAttributedString.Key("com.muesli.markdown.strong")
    static let muesliMarkdownEmphasis = NSAttributedString.Key("com.muesli.markdown.emphasis")
    static let muesliMarkdownCode = NSAttributedString.Key("com.muesli.markdown.code")
}

// MARK: - 3. MARKDOWN EDITOR COMMAND
struct MarkdownEditorCommand: Equatable {
    enum Kind: Equatable {
        case heading
        case bold
        case bullet
        case checkbox
        case mark
    }

    let id = UUID()
    let kind: Kind
}

// MARK: - 4. MEETING MARK
/// A mark the operator drops into the notes while recording. The clock format
/// matches the transcript timestamps so a mark can later line up with a line.
enum MeetingMark {
    /// "[HH:mm:ss] " for a date, in the given time zone, with a POSIX locale.
    static func prefix(for date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm:ss"
        return "[\(formatter.string(from: date))] "
    }

    /// The text to insert so the mark starts its own line: a newline first unless
    /// the cursor is at the start of the text or right after a newline.
    static func insertion(prefix: String, textBeforeCursor: String) -> String {
        guard let lastCharacter = textBeforeCursor.last else { return prefix }
        return lastCharacter == "\n" ? prefix : "\n" + prefix
    }
}

// MARK: - 5. MARKDOWN RICH TEXT EDITOR
struct MarkdownRichTextEditor: NSViewRepresentable {
    @Binding var text: String
    @Binding var command: MarkdownEditorCommand?
    var shouldFocus: Bool = false
    var isEditable: Bool = true
    var placeholder: String = "Write notes here..."
    var onTextChange: ((String) -> Void)?
    var onSelectionChange: ((Bool) -> Void)? = nil
    // A stored property, read when the parent builds this value, so Observation rebuilds the
    // editor when the zoom changes. A read only inside updateNSView would not be tracked.
    var zoom: CGFloat = MuesliTheme.zoom.factor

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, command: $command, onTextChange: onTextChange, scale: zoom)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = PlaceholderTextView()
        textView.placeholder = placeholder
        textView.fontScale = zoom
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.usesFontPanel = false
        textView.usesRuler = false
        textView.isAutomaticQuoteSubstitutionEnabled = true
        textView.isAutomaticDashSubstitutionEnabled = true
        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.insertionPointColor = NSColor.muesliHex(MuesliTheme.textPrimaryHex)
        textView.textContainerInset = NSSize(width: 34 * zoom, height: 30 * zoom)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.typingAttributes = context.coordinator.bodyAttributes()
        context.coordinator.apply(markdown: text, to: textView)

        scrollView.documentView = textView
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? PlaceholderTextView else { return }
        textView.placeholder = placeholder
        textView.isEditable = isEditable
        textView.isSelectable = true
        context.coordinator.onTextChange = onTextChange
        context.coordinator.onSelectionChange = onSelectionChange
        context.coordinator.applyZoom(zoom, to: textView)
        if context.coordinator.shouldApplyExternalMarkdown(text) {
            context.coordinator.apply(markdown: text, to: textView)
        }
        if let command {
            context.coordinator.schedule(command, in: textView)
        }
        if shouldFocus, !context.coordinator.didFocus {
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                context.coordinator.didFocus = true
            }
        }
        textView.needsDisplay = true
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        @Binding private var text: String
        @Binding private var command: MarkdownEditorCommand?
        var onTextChange: ((String) -> Void)?
        var onSelectionChange: ((Bool) -> Void)?
        private var lastReportedSelection: Bool?

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            applyPendingZoomIfNeeded(to: textView)
            // AppKit can change selection during SwiftUI updates; publish after that pass.
            DispatchQueue.main.async { [weak self, weak textView] in
                guard let self, let textView else { return }
                let hasSelection = textView.selectedRange().length > 0
                guard hasSelection != self.lastReportedSelection else { return }
                self.lastReportedSelection = hasSelection
                self.onSelectionChange?(hasSelection)
            }
        }

        weak var textView: NSTextView?
        var didFocus = false
        private(set) var currentMarkdown = ""
        private var isApplying = false
        private var isHandlingNewline = false
        private var usesMarkdownStyling = false
        private var lastBindingMarkdown = ""
        private var pendingLocalMarkdown: String?
        private var bindingPublishWorkItem: DispatchWorkItem?
        private var scheduledCommandID: UUID?
        /// The zoom factor the text storage is styled at. The base sizes below are at 100%.
        private(set) var scale: CGFloat
        /// A zoom that arrived while an input method was composing; applied once composition ends.
        private var pendingScale: CGFloat?

        private var bodyFont: NSFont { AppFonts.font(size: 16 * scale) }
        private var boldFont: NSFont { AppFonts.bold(16 * scale) }
        private var headingFont: NSFont { AppFonts.font(size: 26 * scale, weight: .semibold) }
        private let bodyColor = NSColor.labelColor
        private let secondaryColor = NSColor.secondaryLabelColor

        init(
            text: Binding<String>,
            command: Binding<MarkdownEditorCommand?>,
            onTextChange: ((String) -> Void)?,
            scale: CGFloat = 1
        ) {
            _text = text
            _command = command
            self.onTextChange = onTextChange
            self.scale = scale
        }

        func textDidChange(_ notification: Notification) {
            guard !isApplying, let textView = notification.object as? NSTextView else { return }
            applyInlineFormattingIfNeeded(in: textView)
            let markdown = markdownForLiveEdit(from: textView)
            currentMarkdown = markdown
            pendingLocalMarkdown = markdown
            onTextChange?(markdown)
            scheduleBindingPublish(markdown)
            applyPendingZoomIfNeeded(to: textView)
            textView.needsDisplay = true
        }

        /// Restyles the editor for a new zoom factor without touching its text, selection or
        /// undo stack. Headings are recognized by point size and the markdown is serialized from
        /// the attributes, so every run moves by the same ratio and the round trip stays the same.
        func applyZoom(_ newScale: CGFloat, to textView: NSTextView) {
            guard newScale != scale else {
                pendingScale = nil
                return
            }
            // Rewriting attributes under an active input method composition would break it.
            guard !textView.hasMarkedText() else {
                pendingScale = newScale
                return
            }
            pendingScale = nil
            let oldScale = scale
            scale = newScale
            if let placeholderView = textView as? PlaceholderTextView {
                placeholderView.fontScale = newScale
            }
            textView.textContainerInset = NSSize(width: 34 * newScale, height: 30 * newScale)

            let selectedRanges = textView.selectedRanges
            let undoManager = textView.undoManager
            undoManager?.disableUndoRegistration()
            defer { undoManager?.enableUndoRegistration() }
            isApplying = true
            if let storage = textView.textStorage, storage.length > 0 {
                let fullRange = NSRange(location: 0, length: storage.length)
                storage.beginEditing()
                storage.enumerateAttribute(.font, in: fullRange) { value, range, _ in
                    guard let font = value as? NSFont else { return }
                    storage.addAttribute(.font, value: rescaled(font, from: oldScale, to: newScale), range: range)
                }
                storage.enumerateAttribute(.paragraphStyle, in: fullRange) { value, range, _ in
                    guard let style = value as? NSParagraphStyle else { return }
                    storage.addAttribute(.paragraphStyle, value: rescaled(style, from: oldScale, to: newScale), range: range)
                }
                storage.endEditing()
            }
            var typing = textView.typingAttributes
            if let font = typing[.font] as? NSFont {
                typing[.font] = rescaled(font, from: oldScale, to: newScale)
            }
            if let style = typing[.paragraphStyle] as? NSParagraphStyle {
                typing[.paragraphStyle] = rescaled(style, from: oldScale, to: newScale)
            }
            textView.typingAttributes = typing
            textView.selectedRanges = selectedRanges.clamped(to: (textView.string as NSString).length)
            isApplying = false
            textView.needsDisplay = true
        }

        private func applyPendingZoomIfNeeded(to textView: NSTextView) {
            guard let pendingScale, !textView.hasMarkedText() else { return }
            applyZoom(pendingScale, to: textView)
        }

        /// Recovers the 100% length and applies the new factor to it. Rounding the 100% value to
        /// a hundredth of a point keeps rescaled runs equal to freshly rendered ones (16 at 100%
        /// becomes exactly `16 * scale`), so heading detection and line re-rendering stay exact
        /// across repeated zoom steps.
        private func rescaledLength(_ length: CGFloat, from oldScale: CGFloat, to newScale: CGFloat) -> CGFloat {
            guard oldScale > 0 else { return length }
            let base = ((length / oldScale) * 100).rounded() / 100
            return base * newScale
        }

        private func rescaled(_ font: NSFont, from oldScale: CGFloat, to newScale: CGFloat) -> NSFont {
            let size = rescaledLength(font.pointSize, from: oldScale, to: newScale)
            return NSFont(descriptor: font.fontDescriptor, size: size) ?? font
        }

        private func rescaled(_ style: NSParagraphStyle, from oldScale: CGFloat, to newScale: CGFloat) -> NSParagraphStyle {
            guard let copy = style.mutableCopy() as? NSMutableParagraphStyle else { return style }
            copy.lineSpacing = rescaledLength(style.lineSpacing, from: oldScale, to: newScale)
            copy.paragraphSpacing = rescaledLength(style.paragraphSpacing, from: oldScale, to: newScale)
            return copy
        }

        func shouldApplyExternalMarkdown(_ markdown: String) -> Bool {
            if markdown == currentMarkdown {
                lastBindingMarkdown = markdown
                if pendingLocalMarkdown == markdown {
                    pendingLocalMarkdown = nil
                }
                return false
            }
            if pendingLocalMarkdown != nil, markdown == lastBindingMarkdown {
                return false
            }
            return true
        }

        func textView(
            _ textView: NSTextView,
            shouldChangeTextIn affectedCharRange: NSRange,
            replacementString: String?
        ) -> Bool {
            guard !isHandlingNewline else { return true }
            guard replacementString == "\n" else { return true }
            continueListIfNeeded(in: textView, affectedCharRange: affectedCharRange)
            return false
        }

        func apply(markdown: String, to textView: NSTextView) {
            let selectedRanges = textView.selectedRanges
            isApplying = true
            usesMarkdownStyling = Self.markdownNeedsRichRendering(markdown)
            textView.textStorage?.setAttributedString(attributedString(from: markdown))
            textView.typingAttributes = bodyAttributes()
            textView.selectedRanges = selectedRanges.clamped(to: (textView.string as NSString).length)
            currentMarkdown = markdown
            lastBindingMarkdown = markdown
            pendingLocalMarkdown = nil
            isApplying = false
            textView.needsDisplay = true
        }

        /// AppKit editor mutations publish SwiftUI bindings, so they cannot run
        /// synchronously from `updateNSView`. Queue each toolbar command once
        /// and restore the selection captured when SwiftUI delivered it.
        func schedule(_ command: MarkdownEditorCommand, in textView: NSTextView) {
            guard scheduledCommandID != command.id else { return }
            scheduledCommandID = command.id
            let selectedRanges = textView.selectedRanges

            DispatchQueue.main.async { [weak self, weak textView] in
                guard let self, let textView else { return }
                textView.selectedRanges = selectedRanges.clamped(to: (textView.string as NSString).length)
                self.perform(command.kind, in: textView)
                if self.command?.id == command.id {
                    self.command = nil
                }
            }
        }

        func perform(_ command: MarkdownEditorCommand.Kind, in textView: NSTextView) {
            switch command {
            case .heading:
                applyHeading(in: textView)
            case .bold:
                toggleBold(in: textView)
            case .bullet:
                insertLinePrefix("• ", in: textView)
            case .checkbox:
                insertLinePrefix("☐ ", in: textView)
            case .mark:
                insertMark(in: textView)
            }
            usesMarkdownStyling = true
            let markdown = serializedMarkdown(from: textView)
            currentMarkdown = markdown
            pendingLocalMarkdown = markdown
            onTextChange?(markdown)
            publishBinding(markdown)
            textView.needsDisplay = true
            DispatchQueue.main.async { [weak textView] in
                guard let textView else { return }
                textView.window?.makeFirstResponder(textView)
            }
        }

        private func scheduleBindingPublish(_ markdown: String) {
            bindingPublishWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                self?.publishBinding(markdown)
            }
            bindingPublishWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
        }

        private func publishBinding(_ markdown: String) {
            bindingPublishWorkItem?.cancel()
            bindingPublishWorkItem = nil
            guard text != markdown else {
                lastBindingMarkdown = markdown
                if pendingLocalMarkdown == markdown {
                    pendingLocalMarkdown = nil
                }
                return
            }
            text = markdown
            lastBindingMarkdown = markdown
            if pendingLocalMarkdown == markdown {
                pendingLocalMarkdown = nil
            }
        }

        func bodyAttributes() -> [NSAttributedString.Key: Any] {
            [
                .font: bodyFont,
                .foregroundColor: bodyColor,
                .paragraphStyle: paragraphStyle(spacing: 8, lineHeightMultiple: 1.08)
            ]
        }

        private func attributedString(from markdown: String) -> NSAttributedString {
            let result = NSMutableAttributedString()
            let lines = markdown.components(separatedBy: .newlines)
            for (index, rawLine) in lines.enumerated() {
                result.append(renderedLine(from: rawLine))
                if index < lines.count - 1 {
                    result.append(NSAttributedString(string: "\n", attributes: bodyAttributes()))
                }
            }
            return result
        }

        private func renderedLine(from markdown: String) -> NSAttributedString {
            let parsed = parseLine(markdown)
            // Keep an empty typed heading marker until the user enters its
            // first character. An empty attributed string cannot carry the
            // heading font, so stripping "# " here would strand the caret at
            // the start of an unstyled paragraph.
            if markdown == "# " {
                return NSAttributedString(string: markdown, attributes: bodyAttributes())
            }
            return inlineAttributedString(from: parsed.displayText, attributes: parsed.attributes)
        }

        /// Re-renders only the paragraph containing the caret. The stored
        /// binding remains Markdown while the NSTextView contains the visible
        /// WYSIWYG text, so typing a closing delimiter can immediately promote
        /// the completed span without reparsing the whole document.
        private func applyInlineFormattingIfNeeded(in textView: NSTextView) {
            guard let storage = textView.textStorage, storage.length > 0 else { return }

            let selection = textView.selectedRange()
            let full = storage.string as NSString
            let paragraph = full.paragraphRange(for: NSRange(
                location: min(selection.location, full.length),
                length: 0
            ))
            let displayRange = NSRange(
                location: paragraph.location,
                length: paragraph.length > 0 && paragraph.upperBound <= full.length
                    && full.character(at: paragraph.upperBound - 1) == 10
                    ? paragraph.length - 1
                    : paragraph.length
            )
            guard displayRange.location + displayRange.length <= storage.length else { return }

            let markdown = markdownLine(from: storage, range: displayRange)
            let rendered = renderedLine(from: markdown)
            let current = storage.attributedSubstring(from: displayRange)
            usesMarkdownStyling = usesMarkdownStyling || Self.markdownNeedsRichRendering(markdown)

            guard !current.isEqual(to: rendered) else { return }

            let localSelectionLocation = max(0, selection.location - displayRange.location)
            let localSelectionEnd = max(
                localSelectionLocation,
                selection.location + selection.length - displayRange.location
            )
            isApplying = true
            storage.replaceCharacters(in: displayRange, with: rendered)
            isApplying = false

            // Most edits occur at the caret. Clamping against the rendered
            // line keeps the caret at the end after delimiters disappear and
            // preserves ordinary mid-line edits without a full text reset.
            let newLocation = displayRange.location + min(localSelectionLocation, rendered.length)
            let newEnd = displayRange.location + min(localSelectionEnd, rendered.length)
            textView.setSelectedRange(NSRange(
                location: newLocation,
                length: max(0, newEnd - newLocation)
            ))
        }

        private func markdownForLiveEdit(from textView: NSTextView) -> String {
            // Plain note taking should stay on the NSTextView fast path. Full
            // markdown serialization walks every attribute run, which is only
            // needed after the user has used rich editor commands or opened
            // notes that already contain markdown structure.
            guard usesMarkdownStyling else {
                return textView.string
            }
            return serializedMarkdown(from: textView)
        }

        private static func markdownNeedsRichRendering(_ markdown: String) -> Bool {
            markdown
                .components(separatedBy: .newlines)
                .contains { line in
                    line.hasPrefix("# ")
                        || line.hasPrefix("- ")
                        || line.hasPrefix("- [ ] ")
                        || line.hasPrefix("- [x] ")
                        || line.hasPrefix("- [X] ")
                        || line.contains("*")
                        || line.contains("`")
                        || line.contains("[")
                }
        }

        private func parseLine(_ line: String) -> (displayText: String, attributes: [NSAttributedString.Key: Any]) {
            if line.hasPrefix("# ") {
                return (
                    String(line.dropFirst(2)),
                    [
                        .font: headingFont,
                        .foregroundColor: bodyColor,
                        .paragraphStyle: paragraphStyle(spacing: 14, lineHeightMultiple: 1.02)
                    ]
                )
            }
            if line.hasPrefix("- [ ] ") {
                return ("☐ " + line.dropFirst(6), bodyAttributes())
            }
            if line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ") {
                return ("☑ " + line.dropFirst(6), bodyAttributes())
            }
            if line.hasPrefix("- ") {
                return ("• " + line.dropFirst(2), bodyAttributes())
            }
            return (line, bodyAttributes())
        }

        private func inlineAttributedString(
            from markdown: String,
            attributes: [NSAttributedString.Key: Any]
        ) -> NSAttributedString {
            let result = NSMutableAttributedString()
            let parsed = MarkdownInlineParser.parse(markdown)
            let baseFont = attributes[.font] as? NSFont ?? bodyFont

            for run in parsed.runs {
                let text = String(parsed[run.range].characters)
                guard !text.isEmpty else { continue }

                var runAttributes = attributes
                var font = baseFont
                let intent = run.inlinePresentationIntent
                let isStrong = intent?.contains(.stronglyEmphasized) == true
                let isEmphasized = intent?.contains(.emphasized) == true
                let isCode = intent?.contains(.code) == true

                if isCode {
                    font = NSFont.monospacedSystemFont(ofSize: font.pointSize, weight: .regular)
                    runAttributes[.muesliMarkdownCode] = true
                }
                if isEmphasized {
                    font = italicVersion(of: font)
                    runAttributes[.muesliMarkdownEmphasis] = true
                }
                if isStrong {
                    font = boldVersion(of: font)
                    runAttributes[.muesliMarkdownStrong] = true
                }
                runAttributes[.font] = font
                if let link = run.link {
                    runAttributes[.link] = link
                }
                append(text, to: result, attributes: runAttributes)
            }
            return result
        }

        private func append(
            _ string: String,
            to result: NSMutableAttributedString,
            attributes: [NSAttributedString.Key: Any]
        ) {
            guard !string.isEmpty else { return }
            result.append(NSAttributedString(string: string, attributes: attributes))
        }

        private func applyHeading(in textView: NSTextView) {
            let ranges = paragraphRanges(for: textView)
            guard let storage = textView.textStorage else { return }
            let removeHeading = ranges.allSatisfy { range in
                range.length > 0 && lineIsHeading(storage: storage, range: range)
            }
            isApplying = true
            for range in ranges {
                if removeHeading {
                    storage.addAttributes(bodyAttributes(), range: range)
                } else {
                    storage.addAttributes([
                        .font: headingFont,
                        .foregroundColor: bodyColor,
                        .paragraphStyle: paragraphStyle(spacing: 14, lineHeightMultiple: 1.02)
                    ], range: range)
                }
            }
            isApplying = false
        }

        private func toggleBold(in textView: NSTextView) {
            let selectedRange = textView.selectedRange()
            if selectedRange.length == 0 {
                var attributes = textView.typingAttributes
                let currentFont = attributes[.font] as? NSFont ?? bodyFont
                attributes[.font] = isBold(currentFont) ? bodyFont : boldVersion(of: currentFont)
                textView.typingAttributes = attributes
                return
            }
            guard let storage = textView.textStorage else { return }
            let shouldUnbold = selectionIsBold(in: storage, range: selectedRange)
            isApplying = true
            storage.enumerateAttribute(.font, in: selectedRange) { value, range, _ in
                let currentFont = value as? NSFont ?? bodyFont
                let replacement = shouldUnbold ? regularVersion(of: currentFont) : boldVersion(of: currentFont)
                storage.addAttribute(.font, value: replacement, range: range)
            }
            isApplying = false
        }

        private func insertLinePrefix(_ prefix: String, in textView: NSTextView) {
            let ranges = paragraphRanges(for: textView)
            let full = textView.string as NSString
            let replacements = ranges.map { range in
                let existingLine = full.substring(with: range).trimmingCharacters(in: .newlines)
                return prefix + removingListPrefix(from: existingLine)
            }

            isApplying = true
            var totalDelta = 0
            for (range, replacement) in zip(ranges, replacements).reversed() {
                textView.replaceCharacters(in: range, with: replacement)
                totalDelta += replacement.count - range.length
            }
            isApplying = false

            guard let firstRange = ranges.first, let lastRange = ranges.last else { return }
            if ranges.count == 1 {
                textView.setSelectedRange(NSRange(location: firstRange.location + replacements[0].count, length: 0))
            } else {
                let originalEnd = lastRange.location + lastRange.length
                textView.setSelectedRange(NSRange(location: firstRange.location, length: originalEnd + totalDelta - firstRange.location))
            }
        }

        private func removingListPrefix(from line: String) -> String {
            for existingPrefix in ["• ", "☐ ", "☑ "] where line.hasPrefix(existingPrefix) {
                return String(line.dropFirst(existingPrefix.count))
            }
            return line
        }

        /// Marks the current moment by starting a new notes line with the clock time.
        /// The text goes through the text view's own insertion path so one undo step
        /// puts the notes back the way they were.
        private func insertMark(in textView: NSTextView) {
            let selection = textView.selectedRange()
            let full = textView.string as NSString
            let cursor = min(selection.location, full.length)
            let remaining = max(full.length - cursor, 0)
            let replacement = NSRange(location: cursor, length: min(selection.length, remaining))
            let prefix = MeetingMark.prefix(for: Date(), timeZone: .current)
            let insertion = MeetingMark.insertion(prefix: prefix, textBeforeCursor: full.substring(to: cursor))
            textView.insertText(insertion, replacementRange: replacement)
        }

        private func continueListIfNeeded(in textView: NSTextView, affectedCharRange: NSRange) {
            let full = textView.string as NSString
            let paragraphRange = full.paragraphRange(for: affectedCharRange)
            let line = full.substring(with: paragraphRange).trimmingCharacters(in: .newlines)
            let prefix: String?
            if line.hasPrefix("• ") {
                prefix = line == "• " ? nil : "\n• "
            } else if line.hasPrefix("☐ ") {
                prefix = line == "☐ " ? nil : "\n☐ "
            } else if line.hasPrefix("☑ ") {
                prefix = line == "☑ " ? nil : "\n☐ "
            } else {
                prefix = "\n"
            }
            isHandlingNewline = true
            defer { isHandlingNewline = false }
            if prefix == nil {
                // Exiting empty list item — delete the marker line, leave a plain newline
                let exitText = paragraphRange.upperBound < full.length ? "\n" : ""
                textView.insertText(exitText, replacementRange: paragraphRange)
            } else {
                textView.insertText(prefix!, replacementRange: affectedCharRange)
            }
        }

        private func paragraphRanges(for textView: NSTextView) -> [NSRange] {
            let selectedRange = textView.selectedRange()
            let full = textView.string as NSString
            guard full.length > 0 else { return [NSRange(location: 0, length: 0)] }
            return full.paragraphRanges(for: selectedRange).map { range in
                NSRange(location: range.location, length: max(range.length - 1, 0))
            }
        }

        func serializedMarkdown(from textView: NSTextView) -> String {
            guard let storage = textView.textStorage else { return textView.string }
            var lines: [String] = []
            let full = storage.string as NSString
            let fullRange = NSRange(location: 0, length: full.length)
            full.enumerateSubstrings(in: fullRange, options: [.byLines, .substringNotRequired]) { _, range, _, _ in
                lines.append(self.markdownLine(from: storage, range: range))
            }
            if storage.string.hasSuffix("\n") {
                lines.append("")
            }
            return lines.joined(separator: "\n")
        }

        private func markdownLine(from storage: NSTextStorage, range: NSRange) -> String {
            let raw = (storage.string as NSString).substring(with: range)
            let prefix: String
            let content: String
            if raw.hasPrefix("☐ ") {
                prefix = "- [ ] "
                content = String(raw.dropFirst(2))
            } else if raw.hasPrefix("☑ ") {
                prefix = "- [x] "
                content = String(raw.dropFirst(2))
            } else if raw.hasPrefix("• ") {
                prefix = "- "
                content = String(raw.dropFirst(2))
            } else if lineIsHeading(storage: storage, range: range) {
                prefix = "# "
                content = raw
            } else {
                prefix = ""
                content = raw
            }
            let contentRange = NSRange(location: range.location + raw.count - content.count, length: content.count)
            return prefix + markdownInline(from: storage, contentRange: contentRange)
        }

        private func markdownInline(from storage: NSTextStorage, contentRange: NSRange) -> String {
            guard contentRange.length > 0 else { return "" }
            var output = ""
            let isHeading = lineIsHeading(storage: storage, range: contentRange)
            storage.enumerateAttributes(in: contentRange) { attrs, range, _ in
                let substring = (storage.string as NSString).substring(with: range)
                let font = attrs[.font] as? NSFont ?? bodyFont
                let isStrong = attrs[.muesliMarkdownStrong] as? Bool == true
                    || (!isHeading && isBold(font))
                let isEmphasized = attrs[.muesliMarkdownEmphasis] as? Bool == true
                let isCode = attrs[.muesliMarkdownCode] as? Bool == true

                var rendered = substring
                if isCode {
                    rendered = "`\(rendered)`"
                } else if isStrong && isEmphasized {
                    rendered = "***\(rendered)***"
                } else if isStrong {
                    rendered = "**\(rendered)**"
                } else if isEmphasized {
                    rendered = "*\(rendered)*"
                }

                if let link = attrs[.link] as? URL {
                    rendered = "[\(rendered)](\(link.absoluteString))"
                } else if let link = attrs[.link] as? String {
                    rendered = "[\(rendered)](\(link))"
                }
                output += rendered
            }
            return output
        }

        private func lineIsHeading(storage: NSTextStorage, range: NSRange) -> Bool {
            guard range.length > 0 else { return false }
            let font = storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont
            return abs((font?.pointSize ?? 0) - headingFont.pointSize) < 0.1
        }

        private func selectionIsBold(in storage: NSTextStorage, range: NSRange) -> Bool {
            guard range.length > 0 else { return false }
            var allBold = true
            storage.enumerateAttribute(.font, in: range) { value, _, stop in
                let font = value as? NSFont ?? bodyFont
                if !isBold(font) {
                    allBold = false
                    stop.pointee = true
                }
            }
            return allBold
        }

        private func isBold(_ font: NSFont) -> Bool {
            NSFontManager.shared.traits(of: font).contains(.boldFontMask)
        }

        private func boldVersion(of font: NSFont) -> NSFont {
            NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
        }

        private func regularVersion(of font: NSFont) -> NSFont {
            NSFontManager.shared.convert(font, toNotHaveTrait: .boldFontMask)
        }

        private func italicVersion(of font: NSFont) -> NSFont {
            NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
        }

        private func paragraphStyle(spacing: CGFloat, lineHeightMultiple: CGFloat) -> NSParagraphStyle {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 4 * scale
            style.paragraphSpacing = spacing * scale
            style.lineHeightMultiple = lineHeightMultiple
            return style
        }
    }
}

// MARK: - 6. PLACEHOLDER TEXT VIEW
private final class PlaceholderTextView: NSTextView {
    var placeholder: String = "" {
        didSet { needsDisplay = true }
    }
    var fontScale: CGFloat = 1 {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        // 5 matches the text container's lineFragmentPadding, which stays at its AppKit default.
        let origin = NSPoint(
            x: textContainerInset.width + 5,
            y: textContainerInset.height
        )
        let attributes: [NSAttributedString.Key: Any] = [
            .font: AppFonts.font(size: 16 * fontScale),
            .foregroundColor: NSColor.placeholderTextColor
        ]
        placeholder.draw(at: origin, withAttributes: attributes)
    }
}

// MARK: - 7. ARRAY EXTENSION
private extension Array where Element == NSValue {
    func clamped(to stringLength: Int) -> [NSValue] {
        map { value in
            let range = value.rangeValue
            let location = Swift.min(range.location, stringLength)
            let length = Swift.min(range.length, Swift.max(stringLength - location, 0))
            return NSValue(range: NSRange(location: location, length: length))
        }
    }
}

// MARK: - 8. NS STRING EXTENSION
private extension NSString {
    func paragraphRanges(for range: NSRange) -> [NSRange] {
        let safeRange = NSRange(location: min(range.location, length), length: min(range.length, max(length - range.location, 0)))
        let paragraphRange = self.paragraphRange(for: safeRange)
        var ranges: [NSRange] = []
        var location = paragraphRange.location
        while location < paragraphRange.upperBound {
            let current = self.paragraphRange(for: NSRange(location: location, length: 0))
            ranges.append(current)
            location = current.upperBound
        }
        return ranges.isEmpty ? [paragraphRange] : ranges
    }
}
