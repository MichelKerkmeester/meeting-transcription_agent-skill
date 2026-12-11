// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Mode Style Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("MuesliModeStyle", .serialized)
struct MuesliModeStyleTests {
    private static let minimumText = 4.5
    private static let minimumEdge = 3.0
    private static let minimumAccentText = 6.0
    /// One text step must read this many times the step below it, so the three stay apart.
    private static let minimumTextStep = 1.6

    /// The roles the published table governs, in the order the table lists them.
    private static let mappedRoles = [
        "backgroundDeep", "backgroundBase", "backgroundRaised", "backgroundHover",
        "surfacePrimary", "surfaceSelected", "surfaceBorder", "borderStrong",
        "textPrimary", "textSecondary", "textTertiary", "defaultAccent",
        "onAccent", "toggleAccent", "joinAction", "joinActionSecondary",
        "recording", "transcribing", "success", "info", "destructiveText", "warningText",
    ]

    /// The six surfaces text and accent text are read on.
    private static let surfaceRoleNames: Set<String> = [
        "backgroundDeep", "backgroundBase", "backgroundRaised", "backgroundHover",
        "surfacePrimary", "surfaceSelected",
    ]

    private static let textRoles = ["textPrimary", "textSecondary", "textTertiary"]

    // MARK: - Mapping reader

    /// Reads the role table the design system publishes, so one table decides the theme values
    /// and a drift fails here instead of reaching a screen. A missing marker or a row that is
    /// not exactly a role and its Dark cell returns nil, which keeps a malformed table loud
    /// rather than short.
    static func roleMap(from text: String) -> [String: String]? {
        let lines = text.components(separatedBy: "\n")
        guard
            let start = lines.firstIndex(where: { $0.contains("<!-- role-map:start -->") }),
            let end = lines.firstIndex(where: { $0.contains("<!-- role-map:end -->") }),
            start < end
        else { return nil }

        var map: [String: String] = [:]
        for line in lines[(start + 1)..<end] {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let cells = tableCells(trimmed)
            guard cells.count == 2 else { return nil }
            // The first row names the columns and the second draws the rule under it.
            if cells[0].lowercased() == "role" { continue }
            if cells.allSatisfy({ cell in !cell.isEmpty && cell.allSatisfy { $0 == "-" || $0 == ":" } }) { continue }
            map[cells[0]] = cells[1]
        }
        return map
    }

    /// A cell is an opaque color written as six hex digits, or an ink at an alpha written as
    /// the same color followed by `@` and the alpha. Anything else is nil, so a typo in the
    /// table can never be read as a color.
    static func parseCell(_ cell: String) -> (rgb: Int, alpha: Double)? {
        let parts = cell.components(separatedBy: "@")
        guard parts.count <= 2,
              let rgb = parseHex(parts[0].trimmingCharacters(in: .whitespaces))
        else { return nil }
        guard parts.count == 2 else { return (rgb, 1) }
        guard let alpha = Double(parts[1].trimmingCharacters(in: .whitespaces)),
              (0.0...1.0).contains(alpha)
        else { return nil }
        return (rgb, alpha)
    }

    private static func tableCells(_ row: String) -> [String] {
        var cells = row.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if cells.first?.isEmpty == true { cells.removeFirst() }
        if cells.last?.isEmpty == true { cells.removeLast() }
        return cells
    }

    private static func parseHex(_ text: String) -> Int? {
        guard text.hasPrefix("#") else { return nil }
        let digits = text.dropFirst()
        guard digits.count == 6, digits.allSatisfy({ $0.isHexDigit }), let value = Int(digits, radix: 16) else { return nil }
        return value
    }

    // MARK: - Tests

    @Test("the role map names every themed role once")
    func roleMapNamesEveryRole() throws {
        let map = try #require(Self.roleMap(from: try Self.mappingText()))
        #expect(Set(map.keys) == Set(Self.mappedRoles), "the map names \(map.keys.sorted()), not the themed roles")
        for role in Self.mappedRoles {
            let cell = try #require(map[role], "the table has no row for \(role)")
            #expect(Self.parseCell(cell) != nil, "\(role) has an unreadable cell: \(cell)")
        }
    }

    @Test("the reader refuses a broken map")
    func readerRefusesBrokenMap() {
        let withoutEnd = """
        <!-- role-map:start -->
        | Role | Dark |
        | --- | --- |
        | backgroundDeep | #000000 |
        """
        #expect(Self.roleMap(from: withoutEnd) == nil)

        let extraCell = """
        <!-- role-map:start -->
        | Role | Dark |
        | --- | --- |
        | backgroundDeep | #000000 | #000000 |
        <!-- role-map:end -->
        """
        #expect(Self.roleMap(from: extraCell) == nil)

        #expect(Self.parseCell("#12345") == nil)
        #expect(Self.parseCell("blue") == nil)
        #expect(Self.parseCell("#FFFFFF @ x") == nil)

        let opaque = Self.parseCell("#0A0B0C")
        #expect(opaque?.rgb == 0x0A0B0C)
        #expect(opaque?.alpha == 1)

        let inked = Self.parseCell("#FFFFFF @ 0.28")
        #expect(inked?.rgb == 0xFFFFFF)
        #expect(inked?.alpha == 0.28)
    }

    @Test("every role resolves to its mapped value")
    func everyRoleResolvesToMappedValue() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))
        let map = try #require(Self.roleMap(from: try Self.mappingText()))

        for entry in Self.roleColors {
            let cell = try #require(map[entry.role], "the table has no cell for \(entry.role)")
            let expected = try #require(Self.parseCell(cell), "\(entry.role) has an unreadable cell: \(cell)")
            let resolved = Self.resolveRGBA(entry.color, in: appearance)
            #expect(Self.matches(resolved.rgb, expected.rgb) && abs(resolved.alpha - expected.alpha) <= 0.01,
                    "\(entry.role): the map says \(cell), the theme resolves \(Self.hex(resolved.rgb)) at \(Self.decimal(resolved.alpha))")
        }

        // AppKit callers read the hex constant directly, so it follows the table too.
        let accentCell = try #require(map["defaultAccent"])
        let accent = try #require(Self.parseCell(accentCell))
        #expect(Self.matches(MuesliTheme.defaultAccentHex, accent.rgb),
                "defaultAccentHex should follow the cell \(accentCell), it is \(Self.hex(MuesliTheme.defaultAccentHex))")
    }

    @Test("text reads at 4.5:1 on every surface")
    func textContrastOnEverySurface() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))

        let surfaces = Self.surfaceColors.map { (role: $0.role, hex: Self.resolve($0.color, in: appearance)) }
        let inks = Self.roleColors
            .filter { Self.textRoles.contains($0.role) }
            .map { (role: $0.role, rgba: Self.resolveRGBA($0.color, in: appearance)) }
        for ink in inks {
            for surface in surfaces {
                // A text role can be an ink at an opacity, so it is blended before it is measured.
                let composited = MuesliContrast.composite(ink.rgba.rgb, opacity: ink.rgba.alpha, over: surface.hex)
                let ratio = MuesliContrast.ratio(composited, surface.hex)
                #expect(ratio >= Self.minimumText,
                        "\(ink.role) reads \(Self.decimal(ratio)):1 on \(surface.role) \(Self.hex(surface.hex))")
            }
        }
    }

    @Test("each text step reads at least 1.6 times the next")
    func textStepsStayApart() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))
        let primary = Self.resolve(MuesliTheme.textPrimary, in: appearance)
        let secondary = Self.resolve(MuesliTheme.textSecondary, in: appearance)
        let tertiary = Self.resolve(MuesliTheme.textTertiary, in: appearance)

        let primaryOverSecondary = MuesliContrast.ratio(primary, secondary)
        #expect(primaryOverSecondary >= Self.minimumTextStep,
                "textPrimary reads \(Self.decimal(primaryOverSecondary)) times textSecondary")
        let secondaryOverTertiary = MuesliContrast.ratio(secondary, tertiary)
        #expect(secondaryOverTertiary >= Self.minimumTextStep,
                "textSecondary reads \(Self.decimal(secondaryOverTertiary)) times textTertiary")
    }

    @Test("a field edge reads at 3:1 on raised, base and primary")
    func fieldEdgeContrast() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))

        let edge = Self.resolveRGBA(MuesliTheme.borderStrong, in: appearance)
        let surfaces: [(role: String, hex: Int)] = [
            ("backgroundRaised", Self.resolve(MuesliTheme.backgroundRaised, in: appearance)),
            ("backgroundBase", Self.resolve(MuesliTheme.backgroundBase, in: appearance)),
            ("surfacePrimary", Self.resolve(MuesliTheme.surfacePrimary, in: appearance)),
        ]
        for surface in surfaces {
            let ink = MuesliContrast.composite(edge.rgb, opacity: edge.alpha, over: surface.hex)
            let ratio = MuesliContrast.ratio(ink, surface.hex)
            #expect(ratio >= Self.minimumEdge,
                    "the field edge reads \(Self.decimal(ratio)):1 on \(surface.role) \(Self.hex(surface.hex))")
        }
    }

    @Test("accent text keeps 6:1 on every surface and on accent tints over the tint surfaces")
    func accentTextContrast() throws {
        let appearance = try #require(NSAppearance(named: .darkAqua))

        let surfaces = Self.surfaceColors.map { (role: $0.role, hex: Self.resolve($0.color, in: appearance)) }
        let fill = Self.resolveRGBA(MuesliTheme.accent, in: appearance)
        let text = Self.resolveRGBA(MuesliTheme.accentText, in: appearance)
        let tints = [MuesliTheme.accentTintRest, MuesliTheme.accentTintHover, MuesliTheme.accentTintPressed]
        for surface in surfaces {
            let plain = MuesliContrast.ratio(text.rgb, surface.hex)
            #expect(plain >= Self.minimumAccentText,
                    "accent text reads \(Self.decimal(plain)):1 on \(surface.role) \(Self.hex(surface.hex))")
            // Tinted controls sit on the deep, base and raised surfaces only, as the palette
            // derivation assumes, so the blends are measured there.
            guard MuesliTheme.tintBaseHexes().contains(surface.hex) else { continue }
            for tint in tints {
                // The tinted control states are fills, so the ink is measured on the blend.
                let tinted = MuesliContrast.composite(fill.rgb, opacity: tint, over: surface.hex)
                let ratio = MuesliContrast.ratio(text.rgb, tinted)
                #expect(ratio >= Self.minimumAccentText,
                        "accent text reads \(Self.decimal(ratio)):1 on the \(Self.decimal(tint)) tint of \(surface.role) \(Self.hex(surface.hex))")
            }
        }
    }

    // MARK: - Helpers

    /// The theme color behind each mapped role, read at call time so a changed role is the one
    /// the checks measure.
    private static var roleColors: [(role: String, color: Color)] {
        [
            ("backgroundDeep", MuesliTheme.backgroundDeep),
            ("backgroundBase", MuesliTheme.backgroundBase),
            ("backgroundRaised", MuesliTheme.backgroundRaised),
            ("backgroundHover", MuesliTheme.backgroundHover),
            ("surfacePrimary", MuesliTheme.surfacePrimary),
            ("surfaceSelected", MuesliTheme.surfaceSelected),
            ("surfaceBorder", MuesliTheme.surfaceBorder),
            ("borderStrong", MuesliTheme.borderStrong),
            ("textPrimary", MuesliTheme.textPrimary),
            ("textSecondary", MuesliTheme.textSecondary),
            ("textTertiary", MuesliTheme.textTertiary),
            ("defaultAccent", MuesliTheme.accent),
            ("onAccent", MuesliTheme.onAccent),
            ("toggleAccent", MuesliTheme.toggleAccent),
            ("joinAction", MuesliTheme.joinAction),
            ("joinActionSecondary", MuesliTheme.joinActionSecondary),
            ("recording", MuesliTheme.recording),
            ("transcribing", MuesliTheme.transcribing),
            ("success", MuesliTheme.success),
            ("info", MuesliTheme.info),
            ("destructiveText", MuesliTheme.destructiveText),
            ("warningText", MuesliTheme.warningText),
        ]
    }

    private static var surfaceColors: [(role: String, color: Color)] {
        roleColors.filter { surfaceRoleNames.contains($0.role) }
    }

    /// This file sits five folders deep inside the product folder, so five parents reach the
    /// folder that holds the design system.
    private static var mappingURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("design-system/styles/mapping.md")
    }

    private static func mappingText() throws -> String {
        try String(contentsOf: mappingURL, encoding: .utf8)
    }

    private static func resolve(_ color: Color, in appearance: NSAppearance) -> Int {
        var hex = 0
        appearance.performAsCurrentDrawingAppearance {
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
            hex = (channel(rgb.redComponent) << 16) | (channel(rgb.greenComponent) << 8) | channel(rgb.blueComponent)
        }
        return hex
    }

    /// The resolved color with its alpha kept, because a role can be an ink at an opacity.
    private static func resolveRGBA(_ color: Color, in appearance: NSAppearance) -> RGBA {
        var result = RGBA(rgb: 0, alpha: 0)
        appearance.performAsCurrentDrawingAppearance {
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
            result = RGBA(
                rgb: (channel(rgb.redComponent) << 16) | (channel(rgb.greenComponent) << 8) | channel(rgb.blueComponent),
                alpha: Double(rgb.alphaComponent)
            )
        }
        return result
    }

    private struct RGBA: Equatable {
        let rgb: Int
        let alpha: Double
    }

    /// Allows one 8-bit step of color-space rounding per channel.
    private static func matches(_ a: Int, _ b: Int) -> Bool {
        [16, 8, 0].allSatisfy { abs(((a >> $0) & 0xFF) - ((b >> $0) & 0xFF)) <= 1 }
    }

    /// Six upper-case digits, so a failure names a color that can be searched for in the table.
    private static func hex(_ rgb: Int) -> String {
        String(format: "#%06X", rgb & 0xFFFFFF)
    }

    private static func decimal(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}
