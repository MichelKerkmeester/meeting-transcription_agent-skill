// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Control Styles
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI

// MARK: - 2. MUESLI MOTION
/// Shared motion policy: short color feedback that is removed entirely under Reduce Motion.
enum MuesliMotion {
    static let feedback = Animation.easeOut(duration: 0.12)
    static let navigation = Animation.easeInOut(duration: 0.15)
    /// Press compression settles almost at once and releases quickly. The action never waits for it.
    static let pressIn = Animation.easeOut(duration: 0.06)
    static let pressRelease = Animation.easeOut(duration: 0.14)
    /// Visual scale of a pressed control. Layout and hit regions keep their full size.
    static let pressedScale: CGFloat = 0.98

    static func animation(_ base: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : base
    }

    /// Pressed colors appear immediately; leaving the pressed state fades back.
    static func stateColorAnimation(pressed: Bool, reduceMotion: Bool) -> Animation? {
        reduceMotion || pressed ? nil : feedback
    }

    /// For actions outside a view body, where the environment value is not at hand.
    static var prefersReducedMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// `withAnimation` that applies the change immediately under Reduce Motion.
    @discardableResult
    static func perform<Result>(_ base: Animation = navigation, _ body: () throws -> Result) rethrows -> Result {
        try withAnimation(prefersReducedMotion ? nil : base, body)
    }
}

// MARK: - 3. MUESLI CONTROL SHAPE
/// The one shape a control uses for its fill, border and hit area.
struct MuesliControlShape: InsettableShape {
    enum Form {
        case rounded(CGFloat)
        case capsule
        case circle
    }

    var form: Form
    var insetAmount: CGFloat = 0

    static func rounded(_ radius: CGFloat = MuesliTheme.cornerMedium) -> MuesliControlShape {
        MuesliControlShape(form: .rounded(radius))
    }
    static let capsule = MuesliControlShape(form: .capsule)
    static let circle = MuesliControlShape(form: .circle)

    func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        switch form {
        case .rounded(let radius):
            return RoundedRectangle(cornerRadius: max(0, radius - insetAmount)).path(in: rect)
        case .capsule:
            return Capsule().path(in: rect)
        case .circle:
            return Circle().path(in: rect)
        }
    }

    func inset(by amount: CGFloat) -> MuesliControlShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

// MARK: - 4. MUESLI BUTTON STYLE
/// Color feedback and restrained resting depth for muesli's custom buttons. Callers keep
/// geometry (padding, height, width) and typography in the label; the style owns fill, border,
/// foreground, hover, pressed, keyboard-focus and disabled colors, and makes the whole shape
/// clickable. Enabled compressing controls rest slightly raised (see `MuesliControlDepth`);
/// pressing removes that depth at once and compresses the drawn control slightly; its layout
/// and hit region do not change. Native focus rings, keyboard activation and shortcuts are
/// unchanged.
struct MuesliButtonStyle: ButtonStyle {
    enum Kind {
        /// Accent fill with `onAccent` content.
        case primary
        /// `recordingFill` with dark ink, for labelled stop/record actions: the one control that
        /// carries a hue, because it is the live state. Success is a status, never a button fill.
        case recording
        /// Neutral `surfacePrimary` fill with a border.
        case secondary
        /// `backgroundRaised` fill with a border, for field-like launchers.
        case raised
        /// Accent tint with `accentText` content.
        case tinted
        /// Neutral border and red text; red tint on hover.
        case destructive
        /// Red tint at rest with red text.
        case destructiveTinted
        /// No resting chrome; hover and press add a neutral fill. The label keeps its foreground.
        case quiet
    }

    var kind: Kind
    var shape: MuesliControlShape = .rounded()
    /// Defaults to bordered for secondary, raised and destructive kinds.
    var bordered: Bool?
    /// Full-width list rows stay flat, without resting depth, and rely on the pressed fill alone.
    var compresses = true

    func makeBody(configuration: Configuration) -> some View {
        MuesliButtonChrome(
            configuration: configuration,
            kind: kind,
            shape: shape,
            bordered: bordered ?? (kind == .secondary || kind == .raised || kind == .destructive || kind == .destructiveTinted),
            compresses: compresses
        )
    }
}

// MARK: - 5. MUESLI BUTTON STYLE SHORTHAND
extension ButtonStyle where Self == MuesliButtonStyle {
    static func muesli(
        _ kind: MuesliButtonStyle.Kind,
        shape: MuesliControlShape = .rounded(),
        bordered: Bool? = nil,
        compresses: Bool = true
    ) -> MuesliButtonStyle {
        MuesliButtonStyle(kind: kind, shape: shape, bordered: bordered, compresses: compresses)
    }
}

// MARK: - 6. MUESLI FLOATING GLASS BUTTON STYLE
/// Native glass is reserved for a small number of floating navigation affordances.
/// The label owns geometry, exactly as it does in the solid control styles.
struct MuesliFloatingGlassButtonStyle: ButtonStyle {
    var shape: MuesliControlShape = .capsule

    func makeBody(configuration: Configuration) -> some View {
        MuesliFloatingGlassChrome(configuration: configuration, shape: shape)
    }
}

// MARK: - 7. MUESLI FLOATING GLASS CHROME
private struct MuesliFloatingGlassChrome: View {
    let configuration: ButtonStyleConfiguration
    let shape: MuesliControlShape
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.muesliZoomExempt) private var exempt
    private var m: MuesliMetrics { exempt ? .fixed : .live }

    var body: some View {
        if #available(macOS 26.0, *),
           !reduceTransparency, contrast != .increased,
           isEnabled {
            configuration.label
                // Keep state feedback even when Reduce Motion disables glass interactivity.
                .background {
                    shape.fill(MuesliTheme.textPrimary.opacity(configuration.isPressed ? 0.11 : 0))
                        .allowsHitTesting(false)
                }
                .glassEffect(.regular.interactive(!reduceMotion), in: shape)
                .overlay {
                    if isFocused {
                        shape.strokeBorder(MuesliTheme.accentText, lineWidth: m.rem(2))
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(shape)
        } else {
            MuesliButtonStyle(kind: .raised, shape: shape)
                .makeBody(configuration: configuration)
        }
    }
}

// MARK: - 8. MUESLI PRESS COMPRESSION
/// Visual-only press compression for custom controls. Apply after fills and borders and before
/// `contentShape`, so the hit region keeps its full unscaled frame. Reduce Motion removes it;
/// color feedback remains.
struct MuesliPressCompression: ViewModifier {
    var isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : (isPressed ? MuesliMotion.pressIn : MuesliMotion.pressRelease)) {
            $0.scaleEffect(isPressed && !reduceMotion ? MuesliMotion.pressedScale : 1)
        }
    }
}

// MARK: - 9. MUESLI CONTROL DEPTH
/// Resting depth for enabled, compressing buttons: solid 1pt edges, no shadows or gradients.
/// - `lifted` (primary, success, recording): keeps its darker lower lip plus inset rim.
/// - `edge` (secondary, raised): now carries a 1 pt white highlight along its top edge, the
///   inset key-cap stroke of the Raycast style, instead of a lip, because a black lip does
///   not read on near-black surfaces.
/// - `rim` (tinted): a quieter same-hue inset rim and no lip.
/// Quiet and destructive kinds, `compresses: false` rows, pressed and disabled controls are flat.
/// Edges sit at the shape's border, inside the label's own padding, never behind text.
enum MuesliControlDepth {
    case none, rim, edge, lifted

    static let lipHeight: CGFloat = 1

    /// Black lip opacity under an opaque face, by Increase Contrast.
    static func lipOpacity(_ depth: MuesliControlDepth, increasedContrast: Bool) -> Double {
        switch depth {
        case .lifted:
            return increasedContrast ? 0.40 : 0.26
        case .edge, .rim, .none:
            return 0
        }
    }

    /// White top-edge highlight opacity, the inset key-cap stroke, by Increase Contrast.
    static func highlightOpacity(_ depth: MuesliControlDepth, increasedContrast: Bool) -> Double {
        switch depth {
        case .edge: return increasedContrast ? 0.16 : 0.10
        case .rim, .lifted, .none: return 0
        }
    }

    static func rimOpacity(_ depth: MuesliControlDepth, increasedContrast: Bool) -> Double {
        switch depth {
        case .lifted: return increasedContrast ? 0.20 : 0.10
        case .rim: return increasedContrast ? 0.26 : 0.14
        case .edge, .none: return 0
        }
    }
}

// MARK: - 10. MUESLI CONTROL STATE
enum MuesliControlState: Equatable {
    case rest, highlighted, pressed, disabled

    init(isEnabled: Bool, isPressed: Bool, isHighlighted: Bool) {
        if !isEnabled {
            self = .disabled
        } else if isPressed {
            self = .pressed
        } else if isHighlighted {
            self = .highlighted
        } else {
            self = .rest
        }
    }
}

// MARK: - 11. MUESLI BUTTON CHROME
private struct MuesliButtonChrome: View {
    let configuration: ButtonStyleConfiguration
    let kind: MuesliButtonStyle.Kind
    let shape: MuesliControlShape
    let bordered: Bool
    let compresses: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.muesliZoomExempt) private var exempt
    /// Actual size under the notch, floating panels and guides; the main window zoom elsewhere.
    private var m: MuesliMetrics { exempt ? .fixed : .live }
    @State private var isHovered = false

    private var state: MuesliControlState {
        MuesliControlState(
            isEnabled: isEnabled,
            isPressed: configuration.isPressed,
            isHighlighted: isHovered || isFocused
        )
    }

    /// Fixed per button, so the layer structure never changes with state or appearance.
    private var depth: MuesliControlDepth {
        guard compresses else { return .none }
        switch kind {
        case .primary, .recording: return .lifted
        case .secondary, .raised: return .edge
        case .tinted: return .rim
        case .destructive, .destructiveTinted, .quiet: return .none
        }
    }

    var body: some View {
        styledLabel
            .background {
                ZStack {
                    shape.fill(baseFill)
                    switch depth {
                    case .lifted:
                        // The lip is the lower edge of an opaque face lifted by a second copy of
                        // the same fill, so the face under the label keeps its exact color.
                        shape.fill(Color.black.opacity(lipOpacity))
                            .allowsHitTesting(false)
                        shape.fill(baseFill)
                            .padding(.bottom, MuesliControlDepth.lipHeight)
                            .allowsHitTesting(false)
                    case .edge:
                        // The highlight is the inset key-cap stroke of the Raycast style; a black
                        // lip disappears on a near-black surface, so a white top edge carries it.
                        shape.fill(Color.white.opacity(highlightOpacity))
                            .allowsHitTesting(false)
                        shape.fill(baseFill)
                            .padding(.top, MuesliControlDepth.lipHeight)
                            .allowsHitTesting(false)
                    case .rim, .none:
                        EmptyView()
                    }
                    shape.fill(stateOverlay)
                    if depth == .lifted || depth == .rim {
                        shape.strokeBorder(rimColor, lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                }
                .animation(MuesliMotion.stateColorAnimation(pressed: state == .pressed, reduceMotion: reduceMotion), value: state)
            }
            .overlay {
                // Quiet controls use fills for hover/press; only keyboard focus draws a ring.
                if isFocused && isEnabled {
                    shape.strokeBorder(MuesliTheme.accentText, lineWidth: m.rem(2))
                        .allowsHitTesting(false)
                } else if bordered {
                    shape.strokeBorder(
                        kind == .destructiveTinted ? MuesliTheme.recording.opacity(0.2) : MuesliTheme.surfaceBorder,
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
                }
            }
            .modifier(MuesliPressCompression(isPressed: compresses && state == .pressed))
            // Outside the scale effect: the full unscaled shape stays clickable while pressed.
            .contentShape(shape)
            .onHover { isHovered = $0 }
    }

    @ViewBuilder
    private var styledLabel: some View {
        if kind == .quiet {
            configuration.label
                .opacity(isEnabled ? 1 : 0.45)
        } else {
            configuration.label
                .foregroundStyle(foreground)
        }
    }

    private var foreground: Color {
        guard isEnabled else { return MuesliTheme.textTertiary }
        switch kind {
        case .primary: return MuesliTheme.onAccent
        case .recording: return MuesliTheme.onRecordingFill
        case .secondary, .raised, .quiet: return MuesliTheme.textPrimary
        case .tinted: return MuesliTheme.accentText
        case .destructive, .destructiveTinted: return MuesliTheme.destructiveText
        }
    }

    /// Depth shows at rest and on hover/focus only; pressed and disabled controls are flat.
    private var isRaised: Bool {
        state == .rest || state == .highlighted
    }

    private var lipOpacity: Double {
        guard isRaised else { return 0 }
        return MuesliControlDepth.lipOpacity(
            depth,
            increasedContrast: colorSchemeContrast == .increased
        )
    }

    private var highlightOpacity: Double {
        guard isRaised else { return 0 }
        return MuesliControlDepth.highlightOpacity(
            depth,
            increasedContrast: colorSchemeContrast == .increased
        )
    }

    /// The same shades the hover/pressed overlays use, so the rim also moves away from the label.
    private var rimColor: Color {
        let opacity = isRaised ? MuesliControlDepth.rimOpacity(depth, increasedContrast: colorSchemeContrast == .increased) : 0
        switch kind {
        case .primary: return MuesliTheme.accentStateShade.opacity(opacity)
        case .recording: return Color.black.opacity(opacity)
        default: return MuesliTheme.accent.opacity(opacity)
        }
    }

    private var baseFill: Color {
        switch (kind, state) {
        case (.primary, .disabled), (.recording, .disabled), (.tinted, .disabled):
            return MuesliTheme.surfacePrimary
        case (.primary, _):
            return MuesliTheme.accent
        case (.recording, _):
            return MuesliTheme.recordingFill
        case (.secondary, _):
            return MuesliTheme.surfacePrimary
        case (.raised, _):
            return MuesliTheme.backgroundRaised
        case (.tinted, .pressed):
            return MuesliTheme.accent.opacity(MuesliTheme.accentTintPressed)
        case (.tinted, .highlighted):
            return MuesliTheme.accent.opacity(MuesliTheme.accentTintHover)
        case (.tinted, _):
            return MuesliTheme.accent.opacity(MuesliTheme.accentTintRest)
        case (.destructive, .pressed), (.destructiveTinted, .pressed):
            return MuesliTheme.recording.opacity(MuesliTheme.destructiveTintPressed)
        case (.destructive, .highlighted), (.destructiveTinted, .highlighted):
            return MuesliTheme.recording.opacity(MuesliTheme.destructiveTintHover)
        case (.destructiveTinted, .rest):
            return MuesliTheme.recording.opacity(MuesliTheme.destructiveTintRest)
        case (.destructive, _), (.destructiveTinted, _), (.quiet, _):
            return .clear
        }
    }

    /// Neutral feedback steps; accent fills shade away from their label instead.
    private var stateOverlay: Color {
        switch (kind, state) {
        case (.primary, .pressed):
            return MuesliTheme.accentStateShade.opacity(MuesliTheme.accentShadePressed)
        case (.primary, .highlighted):
            return MuesliTheme.accentStateShade.opacity(MuesliTheme.accentShadeHover)
        // The recording fill darkens when pressed; its dark label still reads 5.2:1 there.
        case (.recording, .pressed):
            return Color.black.opacity(MuesliTheme.accentShadePressed)
        case (.recording, .highlighted):
            return Color.black.opacity(MuesliTheme.accentShadeHover)
        case (.secondary, .pressed), (.raised, .pressed), (.quiet, .pressed):
            return MuesliTheme.textPrimary.opacity(0.11)
        case (.secondary, .highlighted), (.raised, .highlighted), (.quiet, .highlighted):
            return MuesliTheme.textPrimary.opacity(0.06)
        default:
            return .clear
        }
    }
}

// MARK: - 12. MUESLI TEXT BUTTON
/// A text-only action (Check again, Sign Out, Manage key…) with a 28pt target. The padding is
/// inside the label, so the clickable area exceeds the glyphs without changing their style.
struct MuesliTextButton: View {
    let title: String
    let font: Font
    let color: Color
    let action: () -> Void
    @Environment(\.muesliZoomExempt) private var exempt
    private var m: MuesliMetrics { exempt ? .fixed : .live }

    init(_ title: String, font: Font = MuesliTheme.caption(), color: Color = MuesliTheme.textSecondary, action: @escaping () -> Void) {
        self.title = title
        self.font = font
        self.color = color
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
                .padding(.horizontal, m.rem(6))
                .frame(minHeight: m.rem(28))
        }
        .buttonStyle(.muesli(.quiet))
        .fixedSize()
    }
}

// MARK: - 13. VIEW ROW ACTIVATION
extension View {
    /// Keyboard and VoiceOver activation for a gesture-driven row that cannot become a Button
    /// because it hosts nested controls, a drag source or a context menu. Pointer behavior is
    /// unchanged; the row is focusable only when full keyboard navigation is on.
    func muesliRowActivation(isSelected: Bool = false, action: @escaping () -> Void) -> some View {
        self
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, action)
            .focusable(interactions: .activate)
            .onKeyPress(keys: [.space, .return]) { _ in
                action()
                return .handled
            }
    }
}


// MARK: - 14. VIEW SELECTION OUTLINE
extension View {
    /// A structural selected cue for states whose fill alone is too quiet to read.
    func muesliSelectionOutline(_ selected: Bool, radius: CGFloat = MuesliTheme.cornerSmall) -> some View {
        overlay {
            if selected {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(MuesliTheme.textSecondary, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 15. MUESLI FIELD
/// The two inks of a field. They are named so a test can hold them apart: a plain native field
/// draws its own title in the value's color and weight, so an empty field would read as filled.
enum MuesliFieldStyle {
    /// How much chrome a field draws. A list screen's search bar and the action panel's filter
    /// are bare, as Raycast draws them: no fill and no edge, the bar's hairline is the boundary.
    enum Chrome { case boxed, bare }

    /// Typed text.
    static var valueColor: Color { MuesliTheme.textPrimary }
    /// The prompt an empty field shows: dimmer than typed text, and still legible as a label.
    static var placeholderColor: Color { MuesliTheme.textPlaceholder }
}

extension View {
    /// A native text field in Muesli chrome: a raised fill, a 3:1 edge, the medium radius, a 28 pt
    /// height and an accent focus ring. The native field stays inside, so input methods, undo and
    /// dictation keep working. Pass the field untitled, `TextField("", ...)`, with its text as
    /// `value`: the style draws the placeholder in the placeholder role while `value` is empty,
    /// and names the field for VoiceOver. A field with no placeholder, such as a number, passes
    /// nil and an `accessibilityLabel`. An invalid field draws its edge in the destructive role.
    func muesliField(
        _ placeholder: String?,
        value: String,
        isFocused: Bool,
        isInvalid: Bool = false,
        leadingSymbol: String? = nil,
        trailingAligned: Bool = false,
        font: Font = MuesliTheme.body(),
        accessibilityLabel: String? = nil,
        chrome: MuesliFieldStyle.Chrome = .boxed
    ) -> some View {
        HStack(spacing: chrome == .bare ? rem(10) : MuesliTheme.spacing4) {
            if let leadingSymbol {
                Image(systemName: leadingSymbol)
                    .font(.system(size: rem(chrome == .bare ? 14 : 12), weight: chrome == .bare ? .medium : .regular))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            ZStack(alignment: trailingAligned ? .trailing : .leading) {
                // AppKit draws a resting field's text in its cell, which sets the bundled font
                // heavier than SwiftUI text does. The style draws the resting text and the
                // placeholder itself and shows the native text only while the field edits.
                if !isFocused || value.isEmpty {
                    Text(value.isEmpty ? (placeholder ?? "") : value)
                        .foregroundStyle(value.isEmpty ? MuesliFieldStyle.placeholderColor : MuesliFieldStyle.valueColor)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                self
                    .foregroundStyle(isFocused ? MuesliFieldStyle.valueColor : Color.clear)
                    .accessibilityLabel(accessibilityLabel ?? placeholder ?? "")
            }
        }
        .font(font)
        .padding(.horizontal, chrome == .bare ? 0 : MuesliTheme.spacing8)
        .frame(minHeight: rem(28))
        .background(chrome == .bare ? Color.clear : MuesliTheme.backgroundRaised,
                    in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .overlay {
            if chrome == .boxed {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .strokeBorder(
                        isFocused ? MuesliTheme.accentText : (isInvalid ? MuesliTheme.destructiveText : MuesliTheme.borderStrong),
                        lineWidth: isFocused ? rem(2) : 1
                    )
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 16. MUESLI BADGE

/// The hue a badge carries. A status badge takes the hue of the state it reports; a badge that
/// only names something takes `neutral`, because a hue there would read as a state.
enum MuesliBadgeTone {
    case accent, success, warning, destructive, neutral
}

/// The one small badge look: metadata text on a tint of its own hue, in a 6 point rounded tag. Use it
/// for a status, a source or a tag, so every badge in the app shares one size, one shape and one
/// fill rule. Text stays at the metadata size so a badge never competes with the content beside it.
struct MuesliBadge: View {
    let text: String
    var tone: MuesliBadgeTone = .neutral
    /// Fixed pitch for a short identifier that is read as a token, such as a device name.
    var monospaced = false
    /// A leading glyph, for a badge whose source is read at a glance rather than word by word.
    var symbol: String? = nil
    /// The ink of a neutral badge. A list row's tags take the secondary ink, as Raycast's do.
    var neutralInk: Color = MuesliTheme.textPrimary

    var body: some View {
        HStack(spacing: rem(3)) {
            if let symbol {
                Image(systemName: symbol)
                    .font(MuesliTheme.font(size: 11, weight: .semibold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(MuesliTheme.font(size: 11, weight: .medium, design: monospaced ? .monospaced : .default))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundStyle(toneColor)
        .padding(.horizontal, rem(6))
        .padding(.vertical, rem(2))
        .background(toneFill, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        // A badge keeps its natural width until its column runs out, then truncates its text
        // rather than spilling past the column.
        .fixedSize(horizontal: false, vertical: true)
        .layoutPriority(1)
    }

    /// Text roles rather than raw hues, so the label keeps its contrast on the tint.
    private var toneColor: Color {
        switch tone {
        case .accent: return MuesliTheme.accentText
        case .success: return MuesliTheme.successText
        case .warning: return MuesliTheme.warningText
        case .destructive: return MuesliTheme.destructiveText
        case .neutral: return neutralInk
        }
    }

    /// One tint strength for every hue, so two badges side by side weigh the same.
    private var toneFill: Color {
        switch tone {
        case .accent: return MuesliTheme.accent.opacity(0.12)
        case .success: return MuesliTheme.success.opacity(0.12)
        case .warning: return MuesliTheme.transcribing.opacity(0.12)
        case .destructive: return MuesliTheme.recording.opacity(0.12)
        case .neutral: return MuesliTheme.surfacePrimary
        }
    }
}

// MARK: - 17. MUESLI CARD

extension View {
    /// The one card chrome: a raised fill, a hairline edge and the large radius. A card groups a
    /// block of content, so it leaves the inset to the page that knows its density. It never
    /// carries a state hue; a state belongs to a badge or a glyph inside it.
    func muesliCard(inset: CGFloat = MuesliTheme.spacing16) -> some View {
        self
            .padding(inset)
            .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge))
            .overlay {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge)
                    .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}
