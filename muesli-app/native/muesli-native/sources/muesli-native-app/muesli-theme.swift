// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Theme
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore
import Observation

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
    // Inter on the Raycast scale: headings whisper at 500 and let size do the work, labels sit
    // at 13 to 14, long-form text at 16, and nothing is heavier than 600.
    func title1() -> Font { font(size: 24, weight: .medium) }
    func title2() -> Font { font(size: 20, weight: .medium) }
    func title3() -> Font { font(size: 18, weight: .medium) }
    func headline() -> Font { font(size: 14, weight: .semibold) }
    func reading() -> Font { font(size: 16) }
    func body() -> Font { font(size: 14) }
    func callout() -> Font { font(size: 13) }
    func caption() -> Font { font(size: 12) }
    func captionMedium() -> Font { font(size: 12, weight: .medium) }
    func sectionHeading() -> Font { font(size: 11, weight: .semibold) }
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
    var cornerMedium: CGFloat { rem(8) }
    var cornerLarge: CGFloat { rem(16) }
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
    /// The one appearance muesli draws in. Windows, panels and the app take it, so native
    /// controls and AppKit chrome match the theme's dark values.
    static let appKitAppearanceName: NSAppearance.Name = .darkAqua
    /// Observable like the accent: a zoom change re-runs only the bodies that read a size, and
    /// keeps view identity, focus, drafts, sheets and scroll offsets.
    static let zoom = MuesliZoom()
    static var metrics: MuesliMetrics { .live }
    /// The unzoomed scale, for surfaces that must stay at actual size.
    static let fixed = MuesliMetrics.fixed
    // MARK: - 1. COLORS — BACKGROUNDS (LAYERED)

    // Every value comes from the Raycast Style Reference in design-system/styles/raycast/.
    // Change a value there and here together; `MuesliModeStyleTests` reads the role map in
    // design-system/styles/mapping.md and fails when the two differ.
    static let backgroundDeepHex = 0x040506
    static let backgroundDeep = Color(hex: backgroundDeepHex)

    /// AppKit counterpart of `backgroundDeep`, for window chrome that cannot use SwiftUI colors.
    static let backgroundDeepNSColor = NSColor.muesliHex(backgroundDeepHex)
    static let backgroundBaseHex = 0x07080A
    static let backgroundBase = Color(hex: backgroundBaseHex)
    static let backgroundRaisedHex = 0x111214
    static let backgroundRaised = Color(hex: backgroundRaisedHex)
    static let backgroundHoverHex = 0x161719
    static let backgroundHover = Color(hex: backgroundHoverHex)

    // MARK: - 2. SURFACES (INTERACTIVE ELEMENTS)

    static let surfacePrimaryHex = 0x1B1C1E
    static let surfacePrimary = Color(hex: surfacePrimaryHex)
    static let surfaceSelectedHex = 0x252628
    static let surfaceSelected = Color(hex: surfaceSelectedHex)
    /// Raycast's hairline border: white at this alpha over the card surface gives its 363739 gray.
    static let surfaceBorderAlpha: CGFloat = 0.19
    static let surfaceBorder = Color.white.opacity(surfaceBorderAlpha)
    /// The edge of a field or checkbox, which must read at 3:1 on page and card surfaces. `surfaceBorder` is for dividers and cards.
    static let borderStrongAlpha: CGFloat = 0.36
    static let borderStrong = Color.white.opacity(borderStrongAlpha)
    /// Raycast's list hairline (Graphite): the rule under a search bar, between columns and
    /// above the action bar of a keyboard list screen.
    static let listHairlineHex = surfacePrimaryHex
    static let listHairline = Color(hex: listHairlineHex)
    /// Raycast's Slate: the edge of a key cap, a tag chip, a scope chip and a list card.
    static let listBorderHex = 0x2F3031
    static let listBorder = Color(hex: listBorderHex)

    // MARK: - 3. TEXT HIERARCHY

    // Opaque inks, so a text step reads the same on every surface it sits on. Each step keeps
    // 4.5:1 on all six surfaces, and each step reads at least 1.6 times its neighbour, so
    // primary, secondary and tertiary stay apart.
    static let textPrimaryHex = 0xFFFFFF
    static let textPrimary = Color(hex: textPrimaryHex)
    static let textSecondaryHex = 0xB4B4B5
    static let textSecondary = Color(hex: textSecondaryHex)
    static let textTertiaryHex = 0x8C8D8D
    static let textTertiary = Color(hex: textTertiaryHex)
    /// The prompt inside an empty field. It is the tertiary step, so an empty field reads clearly
    /// dimmer than a typed value, and it keeps 4.5:1 on the field fill because a placeholder is
    /// often the only label a field shows. It adds no fourth text gray.
    static var textPlaceholder: Color { textTertiary }

    // MARK: - 4. ACCENT

    /// Raycast's Mist, its one filled action color. muesli has no chromatic accent: primary
    /// actions, selection, links, focus and sort controls are all drawn from this neutral.
    static let defaultAccentHex = 0xE6E6E6
    static var defaultAccent: Color { Color(hex: defaultAccentHex) }
    /// Raycast's Iron, the label on a Mist fill.
    static let onAccentHex = 0x454647
    /// Ash, the fill of a switch that is on: gray enough that its white knob still reads.
    static let toggleAccentHex = 0x9C9C9D
    /// The accent roles, derived once, so rendering never parses hex or computes contrast.
    static let accentPalette = MuesliAccentPalette(fill: defaultAccentHex)

    /// Fills for primary actions and selection.
    static var accent: Color { accentPalette.fill }
    /// The fill of a switch that is on.
    static let toggleAccent = Color(hex: toggleAccentHex)
    /// Text and glyphs drawn on an `accent` fill: Iron, or white when white contrasts more.
    static var onAccent: Color { accentPalette.onFill }
    /// Link, sort and selected-item text and meaningful icons on neutral surfaces and on accent
    /// tints up to `accentTintPressed`, lightened only as far as needed for 6:1. Never a fill.
    static var accentText: Color { accentPalette.text }
    /// Hover/pressed overlay for `accent` fills; it moves the fill away from `onAccent`.
    static var accentStateShade: Color { accentPalette.stateShade }
    static var accentSubtle: Color { accent.opacity(accentTintRest) }
    /// Tinted control fills (accent at these opacities); `accentText` stays legible on each.
    static let accentTintRest: Double = 0.15
    static let accentTintHover: Double = 0.21
    static let accentTintPressed: Double = 0.27
    /// `accentStateShade` opacities for hovered/focused and pressed accent fills.
    static let accentShadeHover: Double = 0.08
    static let accentShadePressed: Double = 0.16

    // MARK: - 5. SEMANTIC

    // Color marks meaning only: live and recording state, status, destructive actions and a few
    // category tags. Plain controls never carry a hue. The values are Raycast's coral and its
    // supporting washes, plus the Muesli extension amber, all recorded in
    // design-system/styles/raycast/DESIGN.md and design-system/styles/mapping.md.

    /// Raycast's Coral Pulse: recording and live dots, waveforms and badges.
    static let recordingHex = 0xFF6363
    static let recording        = Color(hex: recordingHex)
    /// Muesli extension amber: transcribing and processing.
    static let transcribing     = Color(hex: 0xFFC531)
    /// Raycast's Success Green: a finished, connected or installed state.
    static let success          = Color(hex: 0x59D499)
    /// Raycast's Info Blue: on-screen agent activity, the computer-use cursor and status.
    static let infoHex = 0x56C2FF
    static let info             = Color(hex: infoHex)

    static let darkInkHex = 0x000000
    static let recordingFillHex = 0xFF6363
    /// Labelled stop/record buttons: coral, the one live color, with dark ink so the label reads.
    static let recordingFill = Color(hex: recordingFillHex)
    static let onRecordingFill = Color(hex: darkInkHex)
    /// Text and glyphs drawn on a `success` fill. Never substitute `onAccent`.
    static let onSuccess = Color(hex: darkInkHex)
    /// Join-call split buttons (dashboard and notification). Neutral like every primary action:
    /// a Mist face and a slightly deeper menu segment, both with Iron labels.
    static let joinActionHex = 0xE6E6E6
    static let joinActionSecondaryHex = 0xCDCDCE
    static let joinAction = Color(hex: joinActionHex)
    static let joinActionSecondary = Color(hex: joinActionSecondaryHex)
    static let onJoinAction = Color(hex: onAccentHex)
    static let destructiveTextHex = 0xFF6363
    /// Destructive labels, trash glyphs and error text on neutral surfaces and red tints.
    static let destructiveText = Color(hex: destructiveTextHex)
    static let successTextHex = 0x59D499
    /// Success status labels, legible on cards and success tints.
    static let successText = Color(hex: successTextHex)
    static let warningTextHex = 0xFFC531
    static let warningText = Color(hex: warningTextHex)
    /// Red-tint opacities for destructive control rest, hover and pressed states.
    static let destructiveTintRest: Double = 0.10
    static let destructiveTintHover: Double = 0.13
    static let destructiveTintPressed: Double = 0.16

    /// Opaque surfaces that carry accent text, for contrast derivation and tests.
    static func textSurfaceHexes() -> [Int] {
        [backgroundDeepHex, backgroundBaseHex, backgroundRaisedHex, backgroundHoverHex, surfacePrimaryHex, surfaceSelectedHex]
    }

    /// Surfaces under accent or red tints: deep, base and raised.
    static func tintBaseHexes() -> [Int] {
        Array(textSurfaceHexes().prefix(3))
    }

    // MARK: - 6. TYPOGRAPHY: INTER, AS THE RAYCAST STYLE REFERENCE SETS IT

    /// Text only, scaled by the main window zoom. SF Symbols retain system fonts; code retains
    /// its monospaced design.
    static func font(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        metrics.font(size: size, weight: weight, design: design)
    }

    /// The only place that builds a theme font. `size` is already final: never pass a size here
    /// that should follow the zoom.
    static func unscaledFont(size: CGFloat, weight: Font.Weight, design: Font.Design) -> Font {
        if design == .monospaced { return .system(size: size, weight: weight, design: .monospaced) }
        // The AppKit face carries the tabular figures, so SwiftUI and AppKit text match.
        return Font(AppFonts.font(size: size, weight: nsWeight(weight)) as CTFont)
    }

    /// A system text style that follows the zoom. Keep chained modifiers such as `.weight`.
    static func textStyle(_ style: Font.TextStyle) -> Font { metrics.textStyle(style) }
    /// A native control size that steps with the zoom.
    static func controlSize(_ base: ControlSize) -> ControlSize { metrics.controlSize(base) }
    /// An SF Symbol for an AppKit-drawn menu label that follows the zoom.
    static func menuLabelSymbol(_ name: String) -> Image { metrics.menuLabelSymbol(name) }

    static func font(_ style: Font.TextStyle) -> Font {
        switch style {
        case .largeTitle: return font(size: 32, weight: .semibold)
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
        // Raycast never sets text heavier than 600, so a bold request draws semibold.
        case .semibold, .bold, .heavy, .black: return .semibold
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
}

extension NSColor {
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
