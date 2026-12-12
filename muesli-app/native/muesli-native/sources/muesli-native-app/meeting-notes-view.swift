// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Notes View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore

struct MeetingNotesView: View {
    let markdown: String
    var highlightedRange: NSRange? = nil
    var footer: AnyView? = nil
    var onToggleCheckbox: ((Int) -> Void)? = nil
    /// On a meeting page the notes run the page's full width from its left edge, as a Raycast
    /// document does: 14 point semibold headings and 13 point body text in the secondary ink.
    /// Elsewhere, such as inside a bordered box, they keep an inset, the reading measure and the
    /// reading type, and center.
    var alignsToPageEdge = false

    private var headingOneFont: Font { alignsToPageEdge ? MuesliTheme.font(size: 16, weight: .semibold) : MuesliTheme.title1() }
    private var headingTwoFont: Font { alignsToPageEdge ? MuesliTheme.font(size: 14, weight: .semibold) : MuesliTheme.title3() }
    private var headingThreeFont: Font { alignsToPageEdge ? MuesliTheme.font(size: 13, weight: .semibold) : MuesliTheme.headline() }
    private var bodyFont: Font { alignsToPageEdge ? MuesliTheme.font(size: 13) : MuesliTheme.reading() }
    private var bodyInk: Color { alignsToPageEdge ? MuesliTheme.textSecondary : MuesliTheme.textPrimary }
    private var bodyLineSpacing: CGFloat { alignsToPageEdge ? rem(3) : rem(5) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                let lines = markdown.components(separatedBy: .newlines)
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    markdownLine(line, index: index)
                        .background(index == highlightedLine ? MuesliTheme.surfaceSelected : Color.clear)
                        .id(index)
                }
                if let footer { footer.padding(.top, MuesliTheme.spacing24) }
            }
            .frame(maxWidth: alignsToPageEdge ? .infinity : MuesliTheme.readingWidth, alignment: .leading)
            .padding(.horizontal, alignsToPageEdge ? 0 : MuesliTheme.spacing24)
            .padding(.vertical, MuesliTheme.spacing16)
            .frame(maxWidth: .infinity, alignment: alignsToPageEdge ? .leading : .center)
            .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { if let line = highlightedLine { proxy.scrollTo(line, anchor: .center) } }
        .onChange(of: highlightedRange) { _, _ in if let line = highlightedLine { proxy.scrollTo(line, anchor: .center) } }
        }
    }
    private var highlightedLine: Int? {
        guard let range = highlightedRange, range.location >= 0, range.location <= (markdown as NSString).length else { return nil }
        return (markdown as NSString).substring(to: range.location).components(separatedBy: .newlines).count - 1
    }

    @ViewBuilder
    private func markdownLine(_ rawLine: String, index: Int) -> some View {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        let indentLevel = Self.indentLevel(for: rawLine)
        if line.isEmpty {
            Color.clear
                .frame(height: MuesliTheme.spacing8)
        } else if line.hasPrefix("# ") {
            Text(String(line.dropFirst(2)))
                .font(headingOneFont)
                .foregroundStyle(MuesliTheme.textPrimary)
                .padding(.top, MuesliTheme.spacing8)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if line.hasPrefix("## ") {
            Text(String(line.dropFirst(3)))
                .font(headingTwoFont)
                .foregroundStyle(MuesliTheme.textPrimary)
                .padding(.top, alignsToPageEdge ? rem(10) : MuesliTheme.spacing12)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if line.hasPrefix("### ") {
            Text(String(line.dropFirst(4)))
                .font(headingThreeFont)
                .foregroundStyle(MuesliTheme.textPrimary)
                .padding(.top, MuesliTheme.spacing4)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else if line.hasPrefix("- [ ] ") {
            listRow(text: String(line.dropFirst(6)), indentLevel: indentLevel, systemImage: "square", lineIndex: index)
        } else if line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ") {
            listRow(text: String(line.dropFirst(6)), indentLevel: indentLevel, systemImage: "checkmark.square", iconColor: MuesliTheme.successText, lineIndex: index, checked: true)
        } else if line.hasPrefix("- ") {
            listRow(text: String(line.dropFirst(2)), indentLevel: indentLevel)
        } else if let numbered = Self.numberedListContent(from: line) {
            HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing8) {
                Text(numbered.marker)
                    .font(bodyFont)
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .frame(width: rem(22), alignment: .trailing)
                Text(Self.inline(numbered.text))
                    .font(bodyFont)
                    .foregroundStyle(bodyInk)
                    .lineSpacing(bodyLineSpacing)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, CGFloat(indentLevel) * MuesliTheme.spacing20)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(Self.inline(line))
                .font(bodyFont)
                .foregroundStyle(bodyInk)
                .lineSpacing(bodyLineSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func listRow(
        text: String,
        indentLevel: Int,
        systemImage: String? = nil,
        iconColor: Color = MuesliTheme.textTertiary,
        lineIndex: Int? = nil,
        checked: Bool = false
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing8) {
            if let systemImage {
                if let toggle = onToggleCheckbox, let lineIndex {
                    // The glyph alone is the click target, so a drag across the row text still
                    // selects text instead of ticking a box on the way past.
                    Button {
                        toggle(lineIndex)
                    } label: {
                        Image(systemName: systemImage)
                            .font(.system(size: rem(12)))
                            .foregroundStyle(iconColor)
                            .frame(minWidth: rem(28), minHeight: rem(28))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(width: rem(14), height: rem(14))
                    .help(checked ? "Mark as not done" : "Mark as done")
                    .accessibilityLabel(checked ? "Mark as not done" : "Mark as done")
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: rem(12)))
                        .foregroundStyle(iconColor)
                        .frame(width: rem(14), alignment: .center)
                }
            } else {
                Circle()
                    .fill(MuesliTheme.textTertiary)
                    .frame(width: rem(4), height: rem(4))
                    .offset(y: rem(-2))
                    .frame(width: rem(14), alignment: .center)
            }
            Text(Self.inline(text))
                .font(bodyFont)
                .foregroundStyle(bodyInk)
                .lineSpacing(bodyLineSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, CGFloat(indentLevel) * MuesliTheme.spacing20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Renders inline markdown — bold, italic, code, links — within one line.
    ///
    /// Block structure (headings, lists, checkboxes) is matched by
    /// `markdownLine`, so parsing is inline-only: a stray `#` or `-` in body
    /// text stays literal instead of being re-read as a block marker. Text that
    /// fails to parse falls back to itself, so notes always render.
    static func inline(_ text: String) -> AttributedString {
        MarkdownInlineParser.parse(text)
    }

    private static func indentLevel(for line: String) -> Int {
        let spaces = line.prefix { character in
            character == " " || character == "\t"
        }.reduce(0) { count, character in
            count + (character == "\t" ? 4 : 1)
        }
        return min(spaces / 2, 4)
    }

    private static func numberedListContent(from line: String) -> (marker: String, text: String)? {
        guard let range = line.range(of: #"^\d+\.\s+"#, options: .regularExpression) else {
            return nil
        }
        let marker = line[..<line.index(before: range.upperBound)]
            .trimmingCharacters(in: .whitespaces)
        let text = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !marker.isEmpty, !text.isEmpty else { return nil }
        return (String(marker), text)
    }
}

/// The checkbox line rules for stored notes, kept out of the view so a click can
/// flip one line of the saved text without re-parsing the rendered document.
enum MeetingNotesCheckbox {
    /// The markdown with the checkbox on line `index` flipped, or nil when that
    /// line is not a checkbox line or the index is out of range.
    static func toggled(_ markdown: String, line index: Int) -> String? {
        var lines = markdown.components(separatedBy: "\n")
        guard lines.indices.contains(index) else { return nil }
        let line = lines[index]
        // A document written on Windows carries a carriage return on every line, so
        // the line ending is lifted off before the marker is read and put back after.
        let carriageReturn = line.hasSuffix("\r") ? "\r" : ""
        let content = carriageReturn.isEmpty ? line : String(line.dropLast())
        let indentation = content.prefix { character in character == " " || character == "\t" }
        let body = content.dropFirst(indentation.count)
        let marker: String
        if body.hasPrefix("- [ ] ") {
            marker = "- [x] "
        } else if body.hasPrefix("- [x] ") || body.hasPrefix("- [X] ") {
            marker = "- [ ] "
        } else {
            return nil
        }
        lines[index] = String(indentation) + marker + String(body.dropFirst(6)) + carriageReturn
        return lines.joined(separator: "\n")
    }
}
