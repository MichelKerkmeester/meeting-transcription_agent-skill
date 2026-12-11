// ───────────────────────────────────────────────────────────────
// MODULE: UI Polish Convention Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing

@Suite("UI polish conventions")
struct UIPolishConventionTests {
    /// The views that keep a look of their own or that the shared roles do not govern. The notch,
    /// the floating panels and the permission guides draw a fixed surface, Time Turner stays off,
    /// the Models page is owned by work in flight, the recording and dictation indicators scale
    /// with their own surface, and the style files are where the roles live. The share card is an
    /// exported image, so it keeps the type ramp of the card it draws.
    private static let exempt: Set<String> = [
        "notch-",
        "time-turner-",
        "accessibility-permission-guide",
        "computer-use-question.swift",
        "models-view.swift",
        "muesli-control-styles.swift",
        "muesli-theme.swift",
        "muesli-accent-palette.swift",
        "muesli-segmented-switch.swift",
        "floating-",
        "dictation-indicator",
        "recording-indicator",
        "insights-share-view.swift",
    ]

    /// A line is selected either by a literal substring or by a regular expression.
    private enum Needle {
        case text(String)
        case pattern(String)
    }

    /// Reads every view in the app target except the exempt files and returns each line that still
    /// matches, so a failure can name the site instead of only the view.
    private static func offenders(
        _ needle: Needle,
        exempt: Set<String> = UIPolishConventionTests.exempt
    ) throws -> [(file: String, line: Int, text: String)] {
        let expression: NSRegularExpression
        switch needle {
        case .text(let literal):
            expression = try NSRegularExpression(pattern: NSRegularExpression.escapedPattern(for: literal))
        case .pattern(let pattern):
            expression = try NSRegularExpression(pattern: pattern)
        }
        var found: [(file: String, line: Int, text: String)] = []
        for (name, lines) in try sources(exempt: exempt) {
            for (offset, text) in lines.enumerated() {
                let range = NSRange(text.startIndex..., in: text)
                guard expression.firstMatch(in: text, range: range) != nil else { continue }
                found.append((file: name, line: offset + 1, text: text.trimmingCharacters(in: .whitespaces)))
            }
        }
        return found
    }

    /// Every view in the app target except the exempt files, as lines, sorted by file name.
    private static func sources(
        exempt: Set<String> = UIPolishConventionTests.exempt
    ) throws -> [(name: String, lines: [String])] {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("sources/muesli-native-app")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { name in name.hasSuffix(".swift") && !exempt.contains { name.hasPrefix($0) } }
            .sorted()
        return try names.map { name in
            let source = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
            return (name: name, lines: source.components(separatedBy: "\n"))
        }
    }

    /// One record per site, so the log count matches the number of places still to change.
    private func report(_ hits: [(file: String, line: Int, text: String)]) {
        for hit in hits {
            Issue.record("\(hit.file):\(hit.line): \(hit.text)")
        }
    }

    @Test("Main window buttons use the Muesli button styles")
    func mainWindowButtonsUseMuesliStyles() throws {
        report(try Self.offenders(.text(".borderedProminent")))
        report(try Self.offenders(.text(".buttonStyle(.bordered)")))
    }

    @Test("Accent glyphs use the accent text role")
    func accentGlyphsUseAccentText() throws {
        report(try Self.offenders(.text(".foregroundStyle(MuesliTheme.accent)")))
        report(try Self.offenders(.text(".foregroundColor(MuesliTheme.accent)")))
    }

    @Test("State text uses the theme text roles")
    func stateTextUsesThemeTextRoles() throws {
        // Raw hues stay for fills, dots and waveforms. Text and glyphs that carry a state
        // take the roles, so every state reads at its contrast in every appearance.
        for needle in [
            ".foregroundStyle(.orange)",
            ".foregroundStyle(.red)",
            ".foregroundStyle(Color.orange)",
            ".foregroundStyle(Color.red)",
            "Color.accentColor",
            "Color.primary.opacity("
        ] {
            report(try Self.offenders(.text(needle)))
        }
    }

    @Test("Text and glyphs never take a raw state hue or the raw accent, even inside a condition")
    func foregroundsUseTextRoles() throws {
        // The raw hues are fills, dots and waveforms. Success green, for one, reads at 1.9:1 on
        // white, so a label or a meaningful glyph takes its text role. A hue that only appears in
        // one branch of a condition still lands on screen, so the whole call is judged.
        report(try Self.offenders(
            .pattern(#"\.foreground(Style|Color)\([^)]*MuesliTheme\.(success|transcribing|recording|accent)(?![A-Za-z])"#)))
    }

    @Test("No accent glow shadows")
    func noAccentGlowShadows() throws {
        report(try Self.offenders(.text(".shadow(color: MuesliTheme.accent")))
    }

    @Test("Empty states use the Muesli empty state")
    func emptyStatesUseMuesliEmptyState() throws {
        report(try Self.offenders(.text("ContentUnavailableView")))
    }

    @Test("The Dictionary primary action uses the app primary button")
    func dictionaryPrimaryActionUsesAppButton() throws {
        report(try Self.offenders(.text("DictionaryPrimaryButtonStyle")))
    }

    @Test("Selection never changes font weight")
    func selectionKeepsFontWeight() throws {
        report(try Self.offenders(
            .pattern(#"(isSelected|selected|isActive|isCurrent)\s*\?\s*\.(semibold|bold|medium|regular)\s*:\s*\.(semibold|bold|medium|regular)"#)))
    }

    @Test("Main window text uses the theme text ramp")
    func mainWindowTextUsesThemeTextRamp() throws {
        // `.secondary` resolves against whatever the host surface happens to be, so the same
        // caption changes tone from page to card and drops below the contrast the roles hold.
        report(try Self.offenders(.text(".foregroundStyle(.secondary)")))
        report(try Self.offenders(.text(".foregroundColor(.secondary)")))
    }

    @Test("Main window text is 11 pt or larger")
    func mainWindowTextUsesTheMetadataSizeFloor() throws {
        // A themed size only ever sizes text, so any use below the metadata role is a site to raise.
        // A view that follows or skips the zoom reads the same sizes through its own metrics.
        report(try Self.offenders(.pattern(#"(MuesliTheme|\bm|metrics)\.font\(size:\s*(8|9|10)\b"#)))
        // A system size also sizes an SF Symbol. Only a line that also draws text is judged, so a
        // glyph that is deliberately smaller than the label beside it keeps its own size.
        report(try Self.offenders(.pattern(#"^(?=.*Text\().*\.font\(\.system\(size:\s*rem\((8|9|10)\)"#)))
    }

    @Test("Main window text fields use the Muesli field style")
    func textFieldsUseMuesliField() throws {
        report(try Self.offenders(.text(".textFieldStyle(.roundedBorder)")))
    }

    @Test("A Muesli field leaves its native field untitled, so only the style draws the placeholder")
    func muesliFieldsDrawTheirOwnPlaceholder() throws {
        // A plain native field draws its title in the value's color and weight, so a titled
        // field under the style shows an empty field as filled. The style draws the prompt in
        // the placeholder role instead, and the native field must stay silent.
        for (name, lines) in try Self.sources() {
            for (offset, text) in lines.enumerated() where text.contains(".muesliField(") {
                let field = lines[max(0, offset - 6)..<offset].last { $0.contains("TextField(") }
                guard let field else {
                    Issue.record("\(name):\(offset + 1): no TextField within six lines above the field style")
                    continue
                }
                if !field.contains(#"TextField("""#) {
                    Issue.record("\(name):\(offset + 1): \(field.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
    }
}
