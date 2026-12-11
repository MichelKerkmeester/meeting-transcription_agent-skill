// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Accent Palette
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI

/// WCAG 2.x relative luminance and contrast for 8-bit sRGB hex colors.
enum MuesliContrast {
    static func luminance(_ hex: Int) -> Double {
        func channel(_ value: Int) -> Double {
            let c = Double(value) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel((hex >> 16) & 0xFF)
            + 0.7152 * channel((hex >> 8) & 0xFF)
            + 0.0722 * channel(hex & 0xFF)
    }

    static func ratio(_ a: Int, _ b: Int) -> Double {
        let la = luminance(a)
        let lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// Source-over compositing in encoded sRGB, as opaque layers are usually blended.
    static func composite(_ color: Int, opacity: Double, over base: Int) -> Int {
        mix(base, toward: color, amount: opacity)
    }

    /// Moves each channel `amount` of the way toward `target`. Mixing toward black or white
    /// keeps the hue angle, so a shade stays recognisably the same accent.
    static func mix(_ color: Int, toward target: Int, amount: Double) -> Int {
        func channel(_ shift: Int) -> Int {
            let from = Double((color >> shift) & 0xFF)
            let to = Double((target >> shift) & 0xFF)
            return Int((from + (to - from) * amount).rounded())
        }
        return (channel(16) << 16) | (channel(8) << 8) | channel(0)
    }
}

/// Accent roles derived once from the accent fill. Each role is a fixed color holding a
/// precomputed value, so views do no parsing or contrast work while rendering.
struct MuesliAccentPalette {
    struct Values: Equatable {
        /// The accent fill, unchanged.
        let fill: Int
        /// Iron or white, whichever contrasts more with `fill`.
        let onFill: Int
        /// Same-hue shade with at least 6:1 on neutral surfaces and accent tints.
        let text: Int
        /// Overlay for hover/pressed fills that increases contrast with `onFill`.
        let stateShade: Int
    }

    static let minimumTextContrast = 6.0
    /// Leave headroom above the text target for 8-bit blending and color conversion.
    private static let derivationTarget = minimumTextContrast + 0.1
    private static let shadeSteps = 50

    let values: Values
    let fill: Color
    let onFill: Color
    let text: Color
    let stateShade: Color
    let badgeFill: Color

    init(fill: Int) {
        let values = Self.values(fill: fill)
        self.values = values
        self.fill = Color(hex: values.fill)
        onFill = Color(hex: values.onFill)
        text = Color(hex: values.text)
        stateShade = Color(hex: values.stateShade)
        badgeFill = Color(hex: Self.badgeFillHex(values.fill))
    }

    /// Small white badge labels need a deeper fill on a pale accent.
    static func badgeFillHex(_ fill: Int) -> Int {
        for step in 0...shadeSteps {
            let candidate = MuesliContrast.mix(fill, toward: 0x000000, amount: Double(step) / Double(shadeSteps))
            if MuesliContrast.ratio(0xFFFFFF, candidate) >= 4.6 { return candidate }
        }
        return 0x000000
    }

    static func values(fill: Int) -> Values {
        let white = 0xFFFFFF
        let ink = MuesliTheme.onAccentHex
        let onFill = MuesliContrast.ratio(white, fill) >= MuesliContrast.ratio(ink, fill) ? white : ink
        // Darken under white labels; lighten under dark ones, except near-white fills.
        let stateShade = onFill == white || MuesliContrast.luminance(fill) > 0.6 ? ink : white
        return Values(fill: fill, onFill: onFill, text: accentText(for: fill), stateShade: stateShade)
    }

    /// Every opaque background accent text must remain legible on, including the tinted
    /// control states built from this fill.
    static func textBackgrounds(fill: Int) -> [Int] {
        let tints = [MuesliTheme.accentTintRest, MuesliTheme.accentTintHover, MuesliTheme.accentTintPressed]
        let tinted = MuesliTheme.tintBaseHexes().flatMap { base in
            tints.map { MuesliContrast.composite(fill, opacity: $0, over: base) }
        }
        return MuesliTheme.textSurfaceHexes() + tinted
    }

    private static func accentText(for fill: Int) -> Int {
        let backgrounds = textBackgrounds(fill: fill)
        let target = 0xFFFFFF
        for step in 0...shadeSteps {
            let candidate = MuesliContrast.mix(fill, toward: target, amount: Double(step) / Double(shadeSteps))
            if backgrounds.allSatisfy({ MuesliContrast.ratio(candidate, $0) >= derivationTarget }) {
                return candidate
            }
        }
        return target
    }
}
