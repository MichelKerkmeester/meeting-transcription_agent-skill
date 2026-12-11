// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Theme
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore
import Observation

@Observable
final class MuesliThemeAppearance {
    var ultraDark = false
}

/// The size scale of one surface. `live` follows the main window zoom; `fixed` is the unzoomed
/// scale for the menu bar, notch, floating indicators and exported images.
struct MuesliMetrics: Equatable {
    let factor: CGFloat

    static let fixed = MuesliMetrics(factor: 1)
    static var live: MuesliMetrics { MuesliMetrics(factor: MuesliTheme.zoom.factor) }

    /// Scales a length. Not for hairlines (0.5 and 1 point), opacities, durations, counts,
    /// weights or any other number that is not a length.
    func rem(_ points: CGFloat) -> CGFloat { points * factor }
    func rem(_ size: CGSize) -> CGSize { CGSize(width: rem(size.width), height: rem(size.height)) }

    // Typography
    func font(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        MuesliTheme.unscaledFont(size: size * factor, weight: weight, design: design)
    }
    func title1() -> Font { font(size: 26, weight: .bold) }
    func title2() -> Font { font(size: 20, weight: .semibold) }
    func title3() -> Font { font(size: 18, weight: .semibold) }
    func headline() -> Font { font(size: 15, weight: .semibold) }
    func reading() -> Font { font(size: 15) }
    func body() -> Font { font(size: 14) }
    func callout() -> Font { font(size: 13) }
    func caption() -> Font { font(size: 12) }
    func captionMedium() -> Font { font(size: 12, weight: .medium) }
    func sectionHeading() -> Font { font(size: 12, weight: .semibold) }
    func metadata() -> Font { font(size: 11, weight: .medium) }

    /// System text styles. At actual size this returns the very style value the call site used,
    /// so a `.caption` stays a `.caption`. Other sizes use the style's own AppKit font, resized.
    func textStyle(_ style: Font.TextStyle) -> Font {
        guard factor != 1 else { return Self.styleFont(style) }
        let base = NSFont.preferredFont(forTextStyle: style.appKitStyle)
        return Font(base.withSize(base.pointSize * factor) as CTFont)
    }

    /// Native controls cannot scale continuously, so they step through the control sizes.
    func controlSize(_ base: ControlSize) -> ControlSize {
        guard factor != 1 else { return base }
        let ladder: [ControlSize] = [.mini, .small, .regular, .large, .extraLarge]
        let shift = factor >= 1.75 ? 2 : factor >= 1.25 ? 1 : factor <= 0.75 ? -1 : 0
        let index = ladder.firstIndex(of: base) ?? 2
        return ladder[min(max(index + shift, 0), ladder.count - 1)]
    }

    /// An SF Symbol for the label of a menu that AppKit draws (`.menuStyle(.borderlessButton)`).
    /// AppKit ignores a SwiftUI font on that image and draws it at its control's system font
    /// size, which stops growing at the regular control size. At actual size this is the plain
    /// symbol, so AppKit draws it as before; at other sizes the symbol carries its own size.
    func menuLabelSymbol(_ name: String) -> Image {
        guard factor != 1,
              let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil),
              let sized = symbol.withSymbolConfiguration(
                  NSImage.SymbolConfiguration(pointSize: NSFont.systemFontSize * factor, weight: .regular))
        else { return Image(systemName: name) }
        return Image(nsImage: sized)
    }

    // Layout
    var pageTop: CGFloat { rem(8) }
    var pageInset: CGFloat { rem(32) }
    var readingWidth: CGFloat { rem(720) }
    var pageMaxWidth: CGFloat { rem(960) }
    var pageWideMaxWidth: CGFloat { rem(1240) }
    var spacing4: CGFloat { rem(4) }
    var spacing6: CGFloat { rem(6) }
    var spacing8: CGFloat { rem(8) }
    var spacing12: CGFloat { rem(12) }
    var spacing16: CGFloat { rem(16) }
    var spacing20: CGFloat { rem(20) }
    var spacing24: CGFloat { rem(24) }
    var spacing32: CGFloat { rem(32) }
    var cornerSmall: CGFloat { rem(6) }
    var cornerMedium: CGFloat { rem(10) }
    var cornerLarge: CGFloat { rem(14) }
    var cornerXL: CGFloat { rem(20) }

    private static func styleFont(_ style: Font.TextStyle) -> Font {
        switch style {
        case .largeTitle: return .largeTitle
        case .title: return .title
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption
        case .caption2: return .caption2
        default: return .body
        }
    }
}

private extension Font.TextStyle {
    var appKitStyle: NSFont.TextStyle {
        switch self {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }
}

/// Scales a point literal by the main window zoom. Not for hairlines (0.5 and 1 point),
/// opacities, durations, counts, weights or any other number that is not a length. Never wrap a
/// theme token or a `MuesliTheme.font(size:)` size: those already scale.
func rem(_ points: CGFloat) -> CGFloat { points * MuesliTheme.zoom.factor }

private struct MuesliZoomExemptKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True under the notch, floating panels and other surfaces that stay at actual size. Types
    /// shared with zoomed pages read it and use `MuesliMetrics.fixed` instead of the live scale.
    var muesliZoomExempt: Bool {
        get { self[MuesliZoomExemptKey.self] }
        set { self[MuesliZoomExemptKey.self] = newValue }
    }
}

enum MuesliTheme {
    // Observable palette selection refreshes views without replacing their identity or focus.
    static let appearance = MuesliThemeAppearance()
    /// Observable like `appearance`: a zoom change re-runs only the bodies that read a size, and
    /// keeps view identity, focus, drafts, sheets and scroll offsets.
    static let zoom = MuesliZoom()
    static var metrics: MuesliMetrics { .live }
    /// The unzoomed scale, for surfaces that must stay at actual size.
    static let fixed = MuesliMetrics.fixed
    // MARK: - 1. COLORS — BACKGROUNDS (LAYERED)

    // Each mode takes its values from one Style Reference in design-system/styles/: Light from
    // Granola, Dark from Raycast and Ultra Dark from Warp. Change a value there and here together;
    // `MuesliModeStyleTests` reads the role map in mapping.md and fails when the two differ.
    static let backgroundDeepDarkHex = 0x040506
    static let backgroundDeepLightHex = 0xF7F7F2
    private static let backgroundDeepStandard = Color.adaptive(dark: backgroundDeepDarkHex, light: backgroundDeepLightHex)
    static var backgroundDeep: Color { appearance.ultraDark ? Color(hex: 0x000000) : backgroundDeepStandard }

    /// AppKit counterpart of `backgroundDeep`, for window chrome that cannot use SwiftUI colors.
    private static let backgroundDeepStandardNSColor = NSColor.adaptive(dark: backgroundDeepDarkHex, light: backgroundDeepLightHex)
    static var backgroundDeepNSColor: NSColor { appearance.ultraDark ? .black : backgroundDeepStandardNSColor }
    static let backgroundBaseHex = (dark: 0x07080A, light: 0xFFFFFF)
    private static let backgroundBaseStandard = Color.adaptive(dark: backgroundBaseHex.dark, light: backgroundBaseHex.light)
    static var backgroundBase: Color { appearance.ultraDark ? Color(hex: 0x000000) : backgroundBaseStandard }
    static let backgroundRaisedHex = (dark: 0x111214, light: 0xF1F1EC)
    private static let backgroundRaisedStandard = Color.adaptive(dark: backgroundRaisedHex.dark, light: backgroundRaisedHex.light)
    static var backgroundRaised: Color { appearance.ultraDark ? Color(hex: 0x121212) : backgroundRaisedStandard }
    static let backgroundHoverHex = (dark: 0x161719, light: 0xEAEBE5)
    private static let backgroundHoverStandard = Color.adaptive(dark: backgroundHoverHex.dark, light: backgroundHoverHex.light)
    static var backgroundHover: Color { appearance.ultraDark ? Color(hex: 0x1E1E1D) : backgroundHoverStandard }

    // MARK: - 2. SURFACES (INTERACTIVE ELEMENTS)

    static let surfacePrimaryHex = (dark: 0x1B1C1E, light: 0xE0E0DC)
    private static let surfacePrimaryStandard = Color.adaptive(dark: surfacePrimaryHex.dark, light: surfacePrimaryHex.light)
    static var surfacePrimary: Color { appearance.ultraDark ? Color(hex: 0x181818) : surfacePrimaryStandard }
    static let surfaceSelectedHex = (dark: 0x252628, light: 0xE5EACD)
    private static let surfaceSelectedStandard = Color.adaptive(dark: surfaceSelectedHex.dark, light: surfaceSelectedHex.light)
    static var surfaceSelected: Color { appearance.ultraDark ? Color(hex: 0x292928) : surfaceSelectedStandard }
    private static let surfaceBorderStandard = Color.adaptiveAlpha(
        dark: .white, darkAlpha: 0.08,
        light: .black, lightAlpha: 0.11
    )
    static var surfaceBorder: Color { appearance.ultraDark ? Color.white.opacity(0.28) : surfaceBorderStandard }
    /// The edge of a field or checkbox, which must read at 3:1 on page and card surfaces. `surfaceBorder` is for dividers and cards.
    static let borderStrongAlpha: (dark: CGFloat, light: CGFloat) = (dark: 0.36, light: 0.44)
    private static let borderStrongStandard = Color.adaptiveAlpha(
        dark: .white, darkAlpha: borderStrongAlpha.dark,
        light: .black, lightAlpha: borderStrongAlpha.light
    )
    static var borderStrong: Color { appearance.ultraDark ? Color.white.opacity(borderStrongAlpha.dark) : borderStrongStandard }

    // MARK: - 3. TEXT HIERARCHY

    // Opaque inks from the styles, so a text step reads the same on every surface it sits on.
    // Each step keeps 4.5:1 on all six surfaces of its mode; Ultra Dark keeps the strongest steps.
    static let textPrimaryHex = (dark: 0xE6E6E6, light: 0x0E0F0C)
    private static let textPrimaryStandard = Color.adaptive(dark: textPrimaryHex.dark, light: textPrimaryHex.light)
    static var textPrimary: Color { appearance.ultraDark ? Color(hex: 0xFAF9F6) : textPrimaryStandard }
    static let textSecondaryHex = (dark: 0x9C9C9D, light: 0x454745)
    private static let textSecondaryStandard = Color.adaptive(dark: textSecondaryHex.dark, light: textSecondaryHex.light)
    static var textSecondary: Color { appearance.ultraDark ? Color(hex: 0xB4B4B2) : textSecondaryStandard }
    static let textTertiaryHex = (dark: 0x8C8D8D, light: 0x636360)
    private static let textTertiaryStandard = Color.adaptive(dark: textTertiaryHex.dark, light: textTertiaryHex.light)
    static var textTertiary: Color { appearance.ultraDark ? Color(hex: 0x90908E) : textTertiaryStandard }
    /// The prompt inside an empty field. It is the tertiary step, so an empty field reads clearly
    /// dimmer than a typed value, and it keeps 4.5:1 on the field fill because a placeholder is
    /// often the only label a field shows. It adds no fourth text gray.
    static var textPlaceholder: Color { textTertiary }

    // MARK: - 4. ACCENT

    /// The style accents: Granola's Forest CTA in Light and Raycast's Electric Sky in Dark. A saved
    /// accent replaces them; Ultra Dark draws its primary actions white.
    static let defaultAccentDarkHex = 0x63A1FF
    static let defaultAccentLightHex = 0x5B6F00
    private static let defaultAccentStandard = Color.adaptive(dark: defaultAccentDarkHex, light: defaultAccentLightHex)
    static var defaultAccent: Color { appearance.ultraDark ? Color(hex: 0xFFFFFF) : defaultAccentStandard }
    /// The saved accent, or nil for the adaptive default. Assigning it derives the accent roles
    /// once, so rendering never parses hex or computes contrast.
    static var accentOverrideHex: String? {
        didSet {
            guard accentOverrideHex != oldValue else { return }
            accentPalette = MuesliAccentPalette.palette(forHex: accentOverrideHex)
        }
    }
    private(set) static var accentPalette = MuesliAccentPalette.palette(forHex: nil)

    /// Fills for primary actions and selection. White in Ultra Dark.
    static var accent: Color {
        appearance.ultraDark ? .white : toggleAccent
    }
    /// Switches retain the saved accent in every theme so their on/off state stays clear.
    static var toggleAccent: Color { accentPalette.fill }
    /// Text and glyphs drawn on an `accent` fill: black or white, whichever contrasts more with
    /// the resolved fill in the current appearance.
    static var onAccent: Color { appearance.ultraDark ? Color(hex: darkInkHex) : accentPalette.onFill }
    /// Accent-hued text and meaningful icons on neutral surfaces and on accent tints up to
    /// `accentTintPressed`. A same-hue shade of the saved accent, deepened in Light and
    /// lightened in Dark only as far as needed for 6:1. Never use it as a fill.
    static var accentText: Color { appearance.ultraDark ? .white : accentPalette.text }
    /// Hover/pressed overlay for `accent` fills; it moves the fill away from `onAccent`.
    static var accentStateShade: Color { appearance.ultraDark ? Color(hex: darkInkHex) : accentPalette.stateShade }
    static var accentSubtle: Color { accent.opacity(accentTintRest) }
    /// Tinted control fills (accent at these opacities); `accentText` stays legible on each.
    static let accentTintRest: Double = 0.15
    static let accentTintHover: Double = 0.21
    static let accentTintPressed: Double = 0.27
    /// `accentStateShade` opacities for hovered/focused and pressed accent fills.
    static let accentShadeHover: Double = 0.08
    static let accentShadePressed: Double = 0.16

    // MARK: - 5. SEMANTIC

    /// Dots, waveforms, badges and borders. Use the text/fill roles below for labels.
    static let recording        = Color(hex: 0xEF4444)
    static let transcribing     = Color(hex: 0xF59E0B)
    static let success          = Color(hex: 0x34D399)

    static let darkInkHex = 0x000000
    static let recordingFillHex = 0xDC2626
    /// Labelled stop/record buttons: a deeper shade of `recording` that carries white text.
    static let recordingFill = Color(hex: recordingFillHex)
    static let onRecordingFill = Color.white
    /// Text and glyphs drawn on a `success` fill. Never substitute `onAccent`.
    static let onSuccess = Color(hex: darkInkHex)
    /// Join-call split buttons (dashboard and notification). Dark ink keeps their labels legible.
    static let joinActionHex = 0x33B887
    static let joinActionSecondaryHex = 0x26946B
    static let joinAction = Color(hex: joinActionHex)
    static let joinActionSecondary = Color(hex: joinActionSecondaryHex)
    static let onJoinAction = Color(hex: darkInkHex)
    static let destructiveTextHex = (dark: 0xF87171, light: 0xB91C1C)
    /// Destructive labels, trash glyphs and error text on neutral surfaces and red tints.
    static let destructiveText = Color.adaptive(dark: destructiveTextHex.dark, light: destructiveTextHex.light)
    static let successTextHex = (dark: 0x34D399, light: 0x065F46)
    /// Success status labels; the Light shade stays legible on cards and success tints.
    static let successText = Color.adaptive(dark: successTextHex.dark, light: successTextHex.light)
    static let warningTextHex = (dark: 0xF59E0B, light: 0x92400E)
    static let warningText = Color.adaptive(dark: warningTextHex.dark, light: warningTextHex.light)
    /// Red-tint opacities for destructive control rest, hover and pressed states.
    static let destructiveTintRest: Double = 0.10
    static let destructiveTintHover: Double = 0.13
    static let destructiveTintPressed: Double = 0.16

    /// Opaque Light/Dark surfaces that carry accent text, for contrast derivation and tests.
    static func textSurfaceHexes(dark: Bool) -> [Int] {
        let pairs: [(dark: Int, light: Int)] = [
            (dark: backgroundDeepDarkHex, light: backgroundDeepLightHex),
            backgroundBaseHex, backgroundRaisedHex, backgroundHoverHex, surfacePrimaryHex, surfaceSelectedHex,
        ]
        return pairs.map { dark ? $0.dark : $0.light }
    }

    /// Surfaces under accent or red tints: deep, base and raised.
    static func tintBaseHexes(dark: Bool) -> [Int] {
        Array(textSurfaceHexes(dark: dark).prefix(3))
    }

    // MARK: - 6. TYPOGRAPHY — NUNITO SANS, MATCHING MUESLI.WORKS

    /// Text only, scaled by the main window zoom. SF Symbols retain system fonts; code retains
    /// its monospaced design.
    static func font(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        metrics.font(size: size, weight: weight, design: design)
    }

    /// The only place that builds a theme font. `size` is already final: never pass a size here
    /// that should follow the zoom.
    static func unscaledFont(size: CGFloat, weight: Font.Weight, design: Font.Design) -> Font {
        if design == .monospaced { return .system(size: size, weight: weight, design: .monospaced) }
        AppFonts.registerForRenderingIfNeeded()
        return .custom(AppFonts.postScriptName(weight: nsWeight(weight)), size: size)
    }

    /// A system text style that follows the zoom. Keep chained modifiers such as `.weight`.
    static func textStyle(_ style: Font.TextStyle) -> Font { metrics.textStyle(style) }
    /// A native control size that steps with the zoom.
    static func controlSize(_ base: ControlSize) -> ControlSize { metrics.controlSize(base) }
    /// An SF Symbol for an AppKit-drawn menu label that follows the zoom.
    static func menuLabelSymbol(_ name: String) -> Image { metrics.menuLabelSymbol(name) }

    static func font(_ style: Font.TextStyle) -> Font {
        switch style {
        case .largeTitle: return font(size: 32, weight: .bold)
        case .title: return title1()
        case .title2: return title2()
        case .title3: return title3()
        case .headline: return headline()
        case .subheadline, .callout: return callout()
        case .footnote, .caption: return caption()
        case .caption2: return metadata()
        default: return body()
        }
    }

    private static func nsWeight(_ weight: Font.Weight) -> NSFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }

    // Type, spacing and corner tokens are computed so they follow the observable zoom; the
    // sizes themselves live once, in `MuesliMetrics`.
    static func title1() -> Font { metrics.title1() }
    static func title2() -> Font { metrics.title2() }
    static func title3() -> Font { metrics.title3() }
    static func headline() -> Font { metrics.headline() }
    /// Comfortable long-form text, separate from compact control labels.
    static func reading() -> Font { metrics.reading() }
    static var readingWidth: CGFloat { metrics.readingWidth }
    static var pageMaxWidth: CGFloat { metrics.pageMaxWidth }
    static var pageWideMaxWidth: CGFloat { metrics.pageWideMaxWidth }
    static var pageInset: CGFloat { metrics.pageInset }

    static func body() -> Font { metrics.body() }
    static func callout() -> Font { metrics.callout() }
    static func caption() -> Font { metrics.caption() }
    static func captionMedium() -> Font { metrics.captionMedium() }
    /// Settings and Models group headings, above their cards.
    static func sectionHeading() -> Font { metrics.sectionHeading() }
    /// Badges, keyboard hints and secondary metadata. Not for instructions, warnings or errors.
    static func metadata() -> Font { metrics.metadata() }

    // MARK: - 7. SPACING (4PT GRID)

    /// Top padding for page content and for the sidebar header, so a page's heading lines up
    /// with the app name in the sidebar.
    static var pageTop: CGFloat { metrics.pageTop }

    static var spacing4: CGFloat { metrics.spacing4 }
    static var spacing6: CGFloat { metrics.spacing6 }
    static var spacing8: CGFloat { metrics.spacing8 }
    static var spacing12: CGFloat { metrics.spacing12 }
    static var spacing16: CGFloat { metrics.spacing16 }
    static var spacing20: CGFloat { metrics.spacing20 }
    static var spacing24: CGFloat { metrics.spacing24 }
    static var spacing32: CGFloat { metrics.spacing32 }

    /// One set of opacities for fills, strokes and dimmed content, so two tints that mean the
    /// same thing carry the same strength. The accent tints keep their own roles above.
    static let opacityFaint: Double = 0.05
    static let opacitySubtle: Double = 0.10
    static let opacityLight: Double = 0.20
    static let opacityMedium: Double = 0.40
    static let opacityStrong: Double = 0.60
    static let opacityHeavy: Double = 0.80

    // MARK: - 8. CORNER RADII

    static var cornerSmall: CGFloat { metrics.cornerSmall }
    static var cornerMedium: CGFloat { metrics.cornerMedium }
    static var cornerLarge: CGFloat { metrics.cornerLarge }
    static var cornerXL: CGFloat { metrics.cornerXL }
}

// MARK: - 9. COLOR HELPERS

extension Color {
    init(hex: Int) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }

    static func adaptive(dark: Int, light: Int) -> Color {
        Color(nsColor: NSColor.adaptive(dark: dark, light: light))
    }

    static func adaptiveAlpha(dark: NSColor, darkAlpha: CGFloat, light: NSColor, lightAlpha: CGFloat) -> Color {
        return Color(nsColor: NSColor(name: nil) { appearance in
            return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? dark.withAlphaComponent(darkAlpha)
                : light.withAlphaComponent(lightAlpha)
        })
    }
}

extension NSColor {
    static func adaptive(dark: Int, light: Int) -> NSColor {
        return NSColor(name: nil) { appearance in
            NSColor.muesliHex(appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light)
        }
    }

    /// A fixed color for AppKit surfaces that share `MuesliTheme`'s hex roles.
    static func muesliHex(_ hex: Int) -> NSColor {
        NSColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

/// Page heading used by every dashboard page, so titles stay identical across tabs.
struct PageTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(MuesliTheme.title1())
            .foregroundStyle(MuesliTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The page column every dashboard page shares: the shared top and side insets around a capped
/// width that stays centered in the window with its content leading, so the page title and the
/// left content edge sit in the same place from page to page, however wide the window is.
extension View {
    func muesliPage(wide: Bool = false) -> some View {
        frame(maxWidth: wide ? MuesliTheme.pageWideMaxWidth : MuesliTheme.pageMaxWidth, alignment: .leading)
            .padding(.horizontal, MuesliTheme.pageInset)
            .padding(.top, MuesliTheme.pageTop)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

/// Page title with an optional subtitle and trailing actions aligned to the title's first baseline.
struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let trailing: Trailing

    init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing12) {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                PageTitle(title)
                if let subtitle {
                    Text(subtitle)
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textSecondary)
                }
            }
            trailing
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}
