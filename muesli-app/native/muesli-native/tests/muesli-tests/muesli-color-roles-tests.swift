// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Color Roles Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("MuesliColorRoles", .serialized)
struct MuesliColorRolesTests {
    private static let minimumText = 4.5
    /// Resolved from the theme in the Ultra Dark appearance rather than listed here, so these
    /// checks follow a changed surface instead of passing on a copy that no longer exists.
    private static func ultraDarkSurfaces() throws -> [Int] {
        let originalMode = MuesliTheme.appearance.ultraDark
        defer { MuesliTheme.appearance.ultraDark = originalMode }
        MuesliTheme.appearance.ultraDark = true
        let appearance = try #require(NSAppearance(named: .darkAqua))
        return [
            MuesliTheme.backgroundDeep,
            MuesliTheme.backgroundBase,
            MuesliTheme.backgroundRaised,
            MuesliTheme.backgroundHover,
            MuesliTheme.surfacePrimary,
            MuesliTheme.surfaceSelected,
        ].map { Self.resolve($0, in: appearance) }
    }

    /// Every selectable preset plus a spread of arbitrary saved accents, including extremes.
    private static var accentHexes: [String?] {
        let presets: [String?] = MuesliSettings.accentPresets.map { $0.hex }
        let arbitrary: [String?] = stride(from: 0, through: 0xFFFFFF, by: 0x060709).map { String($0, radix: 16) }
        return presets + arbitrary + ["000000", "ffffff", "808080", "ffff00", "00ffff", "#FF00FF", nil]
    }

    @Test("accent foreground contrasts with the resolved fill in Light and Dark, including pressed shades")
    func onAccentContrast() {
        for hex in Self.accentHexes {
            let palette = MuesliAccentPalette.palette(forHex: hex)
            for dark in [false, true] {
                let values = palette.values(dark: dark)
                #expect(MuesliContrast.ratio(0xFFFFFF, MuesliAccentPalette.badgeFillHex(values.fill)) >= Self.minimumText,
                        "white New label on \(hex ?? "default") badge dark=\(dark)")
                #expect(MuesliContrast.ratio(values.onFill, values.fill) >= Self.minimumText,
                        "onAccent on \(hex ?? "default") dark=\(dark)")
                for opacity in [MuesliTheme.accentShadeHover, MuesliTheme.accentShadePressed] {
                    let shaded = MuesliContrast.composite(values.stateShade, opacity: opacity, over: values.fill)
                    #expect(MuesliContrast.ratio(values.onFill, shaded) >= Self.minimumText,
                            "onAccent on shaded \(hex ?? "default") dark=\(dark) opacity=\(opacity)")
                }
            }
        }
    }

    @Test("accent text has strong contrast on neutral surfaces and accent tints in Light and Dark")
    func accentTextContrast() {
        for hex in Self.accentHexes {
            let palette = MuesliAccentPalette.palette(forHex: hex)
            for dark in [false, true] {
                let values = palette.values(dark: dark)
                for background in MuesliAccentPalette.textBackgrounds(fill: values.fill, dark: dark) {
                    #expect(MuesliContrast.ratio(values.text, background) >= 6.0,
                            "accentText for \(hex ?? "default") dark=\(dark) on \(String(format: "%06X", background))")
                }
            }
        }
    }

    @Test("saved accents are preserved as fills and accent text keeps their hue")
    func savedAccentPreserved() {
        for preset in MuesliSettings.accentPresets where preset.hex != "1e1e2e" {
            let value = Int(preset.hex, radix: 16)!
            let palette = MuesliAccentPalette.palette(forHex: preset.hex)
            #expect(palette.light.fill == value && palette.dark.fill == value)
            for text in [palette.light.text, palette.dark.text] {
                #expect(Self.dominantChannel(text) == Self.dominantChannel(value), "\(preset.name) hue")
            }
        }
        let defaultPalette = MuesliAccentPalette.palette(forHex: "1e1e2e")
        #expect(defaultPalette.light.fill == MuesliTheme.defaultAccentLightHex)
        #expect(defaultPalette.dark.fill == MuesliTheme.defaultAccentDarkHex)
        // Raw sRGB defaults that already pass are not altered.
        #expect(defaultPalette.light.onFill == 0xFFFFFF)
    }

    @Test("saved accent strings parse as before")
    func accentParsing() {
        #expect(MuesliAccentPalette.parsedHex(nil) == nil)
        #expect(MuesliAccentPalette.parsedHex("") == nil)
        #expect(MuesliAccentPalette.parsedHex("1e1e2e") == nil)
        #expect(MuesliAccentPalette.parsedHex("FF0000") == 0xFF0000)
        #expect(MuesliAccentPalette.parsedHex("#ef4444") == 0xEF4444)
        #expect(MuesliAccentPalette.parsedHex("not-a-color") == nil)
    }

    @Test("theme roles resolve the palette for each appearance", arguments: [false, true])
    func themeResolvesPalette(dark: Bool) throws {
        let originalMode = MuesliTheme.appearance.ultraDark
        let originalAccent = MuesliTheme.accentOverrideHex
        defer {
            MuesliTheme.appearance.ultraDark = originalMode
            MuesliTheme.accentOverrideHex = originalAccent
        }
        MuesliTheme.appearance.ultraDark = false
        let appearance = try #require(NSAppearance(named: dark ? .darkAqua : .aqua))
        for preset in MuesliSettings.accentPresets {
            MuesliTheme.accentOverrideHex = preset.hex == "1e1e2e" ? nil : preset.hex
            let expected = MuesliAccentPalette.palette(forHex: preset.hex).values(dark: dark)
            #expect(Self.matches(Self.resolve(MuesliTheme.accent, in: appearance), expected.fill), "\(preset.name) fill")
            #expect(Self.matches(Self.resolve(MuesliTheme.onAccent, in: appearance), expected.onFill), "\(preset.name) onAccent")
            #expect(Self.matches(Self.resolve(MuesliTheme.accentText, in: appearance), expected.text), "\(preset.name) text")
            #expect(Self.matches(Self.resolve(MuesliTheme.toggleAccent, in: appearance), expected.fill), "\(preset.name) toggle")
        }
    }

    @Test("Ultra Dark keeps white primary actions, black labels and colored switches")
    func ultraDarkRoles() throws {
        let originalMode = MuesliTheme.appearance.ultraDark
        let originalAccent = MuesliTheme.accentOverrideHex
        defer {
            MuesliTheme.appearance.ultraDark = originalMode
            MuesliTheme.accentOverrideHex = originalAccent
        }
        MuesliTheme.appearance.ultraDark = true
        let appearance = try #require(NSAppearance(named: .darkAqua))
        for preset in MuesliSettings.accentPresets {
            MuesliTheme.accentOverrideHex = preset.hex == "1e1e2e" ? nil : preset.hex
            let fill = Self.resolve(MuesliTheme.accent, in: appearance)
            let label = Self.resolve(MuesliTheme.onAccent, in: appearance)
            let text = Self.resolve(MuesliTheme.accentText, in: appearance)
            let shade = Self.resolve(MuesliTheme.accentStateShade, in: appearance)
            #expect(Self.matches(fill, 0xFFFFFF) && Self.matches(label, 0x000000) && Self.matches(text, 0xFFFFFF))
            #expect(Self.matches(Self.resolve(MuesliTheme.toggleAccent, in: appearance),
                                 MuesliAccentPalette.palette(forHex: preset.hex).dark.fill))
            let pressed = MuesliContrast.composite(shade, opacity: MuesliTheme.accentShadePressed, over: fill)
            #expect(MuesliContrast.ratio(label, pressed) >= Self.minimumText)
            let tints = [MuesliTheme.accentTintRest, MuesliTheme.accentTintHover, MuesliTheme.accentTintPressed]
            for surface in try Self.ultraDarkSurfaces() {
                #expect(MuesliContrast.ratio(text, surface) >= 6.0)
                for tint in tints {
                    let tinted = MuesliContrast.composite(fill, opacity: tint, over: surface)
                    #expect(MuesliContrast.ratio(text, tinted) >= 6.0)
                }
            }
        }
    }

    @Test("swatches preview the switch color and mark selection with a contrasting check")
    func swatchSemantics() throws {
        let originalMode = MuesliTheme.appearance.ultraDark
        defer { MuesliTheme.appearance.ultraDark = originalMode }
        MuesliTheme.appearance.ultraDark = true
        let appearance = try #require(NSAppearance(named: .darkAqua))
        let defaultSwatch = MuesliAccentPalette.palette(forHex: "1e1e2e")
        // The Ultra Dark Default swatch shows the adaptive blue that switches use, not white.
        #expect(Self.matches(Self.resolve(defaultSwatch.fill, in: appearance), MuesliTheme.defaultAccentDarkHex))
        for preset in MuesliSettings.accentPresets {
            let palette = MuesliAccentPalette.palette(forHex: preset.hex)
            for dark in [false, true] {
                let values = palette.values(dark: dark)
                #expect(MuesliContrast.ratio(values.onFill, values.fill) >= 3, "\(preset.name) checkmark")
            }
        }
    }

    @Test("semantic fills carry their own legible foregrounds")
    func semanticFills() {
        let pressed = MuesliTheme.accentShadePressed
        let success = 0x34D399
        let onSuccess = MuesliTheme.darkInkHex
        #expect(MuesliContrast.ratio(onSuccess, success) >= Self.minimumText)
        #expect(MuesliContrast.ratio(onSuccess, MuesliContrast.composite(0xFFFFFF, opacity: pressed, over: success)) >= Self.minimumText)

        let recordingFill = MuesliTheme.recordingFillHex
        #expect(MuesliContrast.ratio(0xFFFFFF, recordingFill) >= Self.minimumText)
        #expect(MuesliContrast.ratio(0xFFFFFF, MuesliContrast.composite(0x000000, opacity: pressed, over: recordingFill)) >= Self.minimumText)

        for join in [MuesliTheme.joinActionHex, MuesliTheme.joinActionSecondaryHex] {
            #expect(MuesliContrast.ratio(MuesliTheme.darkInkHex, join) >= Self.minimumText)
        }
        // Notification "Start" button.
        #expect(MuesliContrast.ratio(0xFFFFFF, MuesliTheme.defaultAccentLightHex) >= Self.minimumText)
    }

    @Test("status and destructive text stay legible on cards and their tints", arguments: [false, true])
    func semanticText(dark: Bool) {
        let surfaces = MuesliTheme.textSurfaceHexes(dark: dark)
        let tintBases = MuesliTheme.tintBaseHexes(dark: dark)
        let destructive = dark ? MuesliTheme.destructiveTextHex.dark : MuesliTheme.destructiveTextHex.light
        let destructiveTints = [MuesliTheme.destructiveTintRest, MuesliTheme.destructiveTintHover, MuesliTheme.destructiveTintPressed]
        let redTinted = tintBases.flatMap { base in destructiveTints.map { MuesliContrast.composite(0xEF4444, opacity: $0, over: base) } }
        for background in surfaces + redTinted {
            #expect(MuesliContrast.ratio(destructive, background) >= Self.minimumText)
        }

        let successText = dark ? MuesliTheme.successTextHex.dark : MuesliTheme.successTextHex.light
        let successTinted = tintBases.map { MuesliContrast.composite(0x34D399, opacity: 0.15, over: $0) }
        for background in surfaces + successTinted {
            #expect(MuesliContrast.ratio(successText, background) >= Self.minimumText)
        }

        let warningText = dark ? MuesliTheme.warningTextHex.dark : MuesliTheme.warningTextHex.light
        for background in surfaces {
            #expect(MuesliContrast.ratio(warningText, background) >= Self.minimumText)
        }
    }

    @Test("a field's placeholder reads clearly dimmer than its value and still at 4.5:1", arguments: ["light", "dark", "ultradark"])
    func fieldPlaceholderAndValue(theme: String) throws {
        let originalMode = MuesliTheme.appearance.ultraDark
        defer { MuesliTheme.appearance.ultraDark = originalMode }
        MuesliTheme.appearance.ultraDark = theme == "ultradark"
        let appearance = try #require(NSAppearance(named: theme == "light" ? .aqua : .darkAqua))
        // The field draws its own fill, and a field also sits straight on a page.
        let surfaces: [Int] = theme == "ultradark"
            ? [MuesliTheme.backgroundRaised, MuesliTheme.backgroundBase].map { Self.resolve($0, in: appearance) }
            : [MuesliTheme.backgroundRaisedHex, MuesliTheme.backgroundBaseHex].map { theme == "dark" ? $0.dark : $0.light }
        let value = Self.resolveRGBA(MuesliFieldStyle.valueColor, in: appearance)
        let placeholder = Self.resolveRGBA(MuesliFieldStyle.placeholderColor, in: appearance)
        #expect(value != placeholder, "the placeholder is drawn in the value color, so an empty field reads as filled (\(theme))")
        for surface in surfaces {
            let valueInk = MuesliContrast.composite(value.rgb, opacity: value.alpha, over: surface)
            let placeholderInk = MuesliContrast.composite(placeholder.rgb, opacity: placeholder.alpha, over: surface)
            let valueRatio = MuesliContrast.ratio(valueInk, surface)
            let placeholderRatio = MuesliContrast.ratio(placeholderInk, surface)
            // A placeholder is often the only label a field shows, so it is text and needs 4.5:1.
            #expect(placeholderRatio >= Self.minimumText,
                    "placeholder \(placeholderRatio) on \(String(format: "%06X", surface)) (\(theme))")
            // Clearly dimmer: the value reads at least twice the contrast of the placeholder.
            #expect(valueRatio >= 2 * placeholderRatio,
                    "value \(valueRatio) against placeholder \(placeholderRatio) on \(String(format: "%06X", surface)) (\(theme))")
        }
    }

    @Test("a field edge marks the field at 3:1 on its own fill and on the page", arguments: ["light", "dark", "ultradark"])
    func fieldEdge(theme: String) throws {
        let originalMode = MuesliTheme.appearance.ultraDark
        defer { MuesliTheme.appearance.ultraDark = originalMode }
        MuesliTheme.appearance.ultraDark = theme == "ultradark"
        let appearance = try #require(NSAppearance(named: theme == "light" ? .aqua : .darkAqua))
        let surfaces: [Int] = theme == "ultradark"
            ? [MuesliTheme.backgroundRaised, MuesliTheme.backgroundBase, MuesliTheme.surfacePrimary].map { Self.resolve($0, in: appearance) }
            : [MuesliTheme.backgroundRaisedHex, MuesliTheme.backgroundBaseHex].map { theme == "dark" ? $0.dark : $0.light }
        let edge = Self.resolveRGBA(MuesliTheme.borderStrong, in: appearance)
        for surface in surfaces {
            let ink = MuesliContrast.composite(edge.rgb, opacity: edge.alpha, over: surface)
            #expect(MuesliContrast.ratio(ink, surface) >= 3.0, "field edge on \(String(format: "%06X", surface)) (\(theme))")
        }
    }

    @Test("control state gives disabled and pressed precedence over hover or focus")
    func controlStatePrecedence() {
        #expect(MuesliControlState(isEnabled: false, isPressed: true, isHighlighted: true) == .disabled)
        #expect(MuesliControlState(isEnabled: true, isPressed: true, isHighlighted: true) == .pressed)
        #expect(MuesliControlState(isEnabled: true, isPressed: false, isHighlighted: true) == .highlighted)
        #expect(MuesliControlState(isEnabled: true, isPressed: false, isHighlighted: false) == .rest)
    }

    @Test("Reduce Motion removes control animations")
    func reduceMotionAnimation() {
        #expect(MuesliMotion.animation(MuesliMotion.feedback, reduceMotion: true) == nil)
        #expect(MuesliMotion.animation(MuesliMotion.feedback, reduceMotion: false) != nil)
    }

    @Test("contrast calculation matches independent sRGB reference pairs")
    func referenceRatios() {
        #expect(abs(MuesliContrast.ratio(0x000000, 0xFFFFFF) - 21) < 0.0001)
        #expect(abs(MuesliContrast.ratio(0xFFFFFF, 0x2563EB) - 5.1686) < 0.0001)
        #expect(abs(MuesliContrast.ratio(0xFFFFFF, 0x6BA3F7) - 2.5588) < 0.0001)
        #expect(abs(MuesliContrast.ratio(0xFFFFFF, 0x34D399) - 1.9224) < 0.0001)
    }

    // MARK: - Helpers

    private static func resolve(_ color: Color, in appearance: NSAppearance) -> Int {
        var hex = 0
        appearance.performAsCurrentDrawingAppearance {
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            func channel(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
            hex = (channel(rgb.redComponent) << 16) | (channel(rgb.greenComponent) << 8) | channel(rgb.blueComponent)
        }
        return hex
    }

    /// The resolved color with its alpha kept, for roles that are an ink at an opacity.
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

    private static func dominantChannel(_ hex: Int) -> Int {
        let channels = [(hex >> 16) & 0xFF, (hex >> 8) & 0xFF, hex & 0xFF]
        return channels.firstIndex(of: channels.max()!)!
    }
}
