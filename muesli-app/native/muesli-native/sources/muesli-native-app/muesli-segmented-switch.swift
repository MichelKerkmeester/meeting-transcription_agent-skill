// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Segmented Switch
// ───────────────────────────────────────────────────────────────
import SwiftUI

/// A two or three way switch drawn from muesli's own buttons instead of the system segmented
/// picker, whose blue-and-white selection and smaller box do not match the app's controls.
/// Segments are `MuesliButtonStyle` buttons on a secondary-style track, so hover, keyboard focus,
/// press and Reduce Motion behave like every other muesli button. The regular switch is as tall
/// as the app's compact primary buttons.
struct MuesliSegmentedSwitch<Option: Hashable>: View {
    /// `.regular` matches a 30 pt primary button on muesli-styled pages; `.compact` is 24 pt, for
    /// toolbars, panel headers and sheets whose neighbours are smaller system controls.
    enum Size {
        case regular
        case compact
    }

    let options: [Option]
    @Binding var selection: Option
    let accessibilityLabel: String
    /// `.primary` for a switch that is the page's own choice (the same fill and label as Record
    /// Voice Note); `.tinted` for a filter that sits below a page's primary action, so the page
    /// keeps a single solid accent control.
    let selectedKind: MuesliButtonStyle.Kind
    let size: Size
    let title: (Option) -> String
    let symbol: (Option) -> String?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.muesliZoomExempt) private var exempt
    /// Actual size under the notch preview and other exempt surfaces; the main window zoom elsewhere.
    private var m: MuesliMetrics { exempt ? .fixed : .live }

    init(
        options: [Option],
        selection: Binding<Option>,
        accessibilityLabel: String,
        selectedKind: MuesliButtonStyle.Kind = .primary,
        size: Size = .regular,
        title: @escaping (Option) -> String,
        symbol: @escaping (Option) -> String? = { _ in nil }
    ) {
        self.options = options
        self._selection = selection
        self.accessibilityLabel = accessibilityLabel
        self.selectedKind = selectedKind
        self.size = size
        self.title = title
        self.symbol = symbol
    }

    private var trackInset: CGFloat { m.rem(2) }
    /// Concentric with the segment so the gap between segment and track edge stays even.
    private var trackRadius: CGFloat { m.cornerSmall + trackInset }

    /// Segment height inside the track; with the inset the switch is 30 pt or 24 pt tall.
    private var segmentHeight: CGFloat { size == .compact ? m.rem(20) : m.rem(26) }
    private var segmentPadding: CGFloat { size == .compact ? m.spacing8 : m.spacing12 }

    var body: some View {
        HStack(spacing: trackInset) {
            ForEach(options, id: \.self) { option in
                segment(option)
            }
        }
        .padding(trackInset)
        .background {
            RoundedRectangle(cornerRadius: trackRadius)
                .fill(MuesliTheme.surfacePrimary)
        }
        .overlay {
            RoundedRectangle(cornerRadius: trackRadius)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
    }

    private func segment(_ option: Option) -> some View {
        let isSelected = selection == option
        return Button {
            guard selection != option else { return }
            // A short cross-fade of the fills; Reduce Motion applies the change at once.
            MuesliMotion.perform { selection = option }
        } label: {
            HStack(spacing: m.rem(6)) {
                if let symbol = symbol(option) {
                    Image(systemName: symbol)
                        .font(.system(size: m.rem(12), weight: .semibold))
                        .accessibilityHidden(true)
                }
                // One weight in both states, so selecting a segment never shifts its width.
                Text(title(option))
                    .font(m.font(size: 12, weight: .semibold))
            }
            // Quiet buttons keep the label's own color, so it is set here for both states.
            .foregroundStyle(isSelected ? selectedForeground : MuesliTheme.textSecondary)
            .padding(.horizontal, segmentPadding)
            .frame(height: segmentHeight)
            // A tint alone cannot carry selection in Ultra Dark, where the accent is white.
            .muesliSelectionOutline(isSelected && selectedKind == .tinted, radius: m.cornerSmall)
        }
        .buttonStyle(.muesli(isSelected ? selectedKind : .quiet, shape: .rounded(m.cornerSmall)))
        .accessibilityLabel(title(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectedForeground: Color {
        // The label color is set here, which would otherwise hide the style's disabled color.
        guard isEnabled else { return MuesliTheme.textTertiary }
        return selectedKind == .tinted ? MuesliTheme.accentText : MuesliTheme.onAccent
    }
}

extension MuesliSegmentedSwitch where Option: CaseIterable, Option.AllCases == [Option] {
    init(
        selection: Binding<Option>,
        accessibilityLabel: String,
        selectedKind: MuesliButtonStyle.Kind = .primary,
        size: Size = .regular,
        title: @escaping (Option) -> String,
        symbol: @escaping (Option) -> String? = { _ in nil }
    ) {
        self.init(
            options: Option.allCases,
            selection: selection,
            accessibilityLabel: accessibilityLabel,
            selectedKind: selectedKind,
            size: size,
            title: title,
            symbol: symbol
        )
    }
}
