// ───────────────────────────────────────────────────────────────
// MODULE: Recording Indicator Style Picker
// ───────────────────────────────────────────────────────────────
import SwiftUI

enum RecordingIndicatorStyle: String, CaseIterable {
    case classic, minimal, notch

    var title: String { rawValue.capitalized }
    var description: String {
        switch self {
        case .classic: return "A compact floating capsule."
        case .minimal: return "A quiet bar until you need it."
        case .notch: return "Activity around your camera notch."
        }
    }
}

extension AppConfig {
    // Interpret existing preferences without resetting anyone's selection.
    var recordingIndicatorStyle: RecordingIndicatorStyle {
        if indicatorAnchor == .notch { return .notch }
        return indicatorHoverStyle == .shortcutPill ? .minimal : .classic
    }

    mutating func selectRecordingIndicatorStyle(_ style: RecordingIndicatorStyle) {
        if style == .notch {
            if indicatorAnchor != .notch { savedFloatingIndicatorAnchor = indicatorAnchor }
            indicatorAnchor = .notch
        } else {
            if indicatorAnchor == .notch {
                indicatorAnchor = savedFloatingIndicatorAnchor.flatMap { $0 == .notch ? nil : $0 } ?? .topCenter
            }
            indicatorHoverStyle = style == .minimal ? .shortcutPill : .classic
        }
    }
}

struct RecordingIndicatorStylePicker: View {
    let selection: RecordingIndicatorStyle
    var accent: Color = MuesliTheme.accent
    let onSelect: (RecordingIndicatorStyle) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: rem(210)), spacing: rem(12))], spacing: rem(12)) {
            ForEach(RecordingIndicatorStyle.allCases, id: \.self) { style in
                Button { onSelect(style) } label: {
                    VStack(spacing: rem(12)) {
                        RecordingIndicatorPreview(style: style, accent: accent)
                            .frame(height: rem(200))
                            .clipShape(RoundedRectangle(cornerRadius: rem(8)))
                            .accessibilityHidden(true)
                        HStack(spacing: rem(8)) {
                            Image(systemName: selection == style ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(selection == style ? MuesliTheme.accentText : MuesliTheme.textSecondary)
                            Text(style.title).font(MuesliTheme.font(.headline))
                        }
                        .frame(maxWidth: .infinity)
                        Text(style.description).font(MuesliTheme.font(.caption)).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: rem(32), alignment: .top)
                    }
                    .padding(rem(12))
                    .background(Color.primary.opacity(0.025))
                    .clipShape(RoundedRectangle(cornerRadius: rem(12)))
                    .overlay {
                        RoundedRectangle(cornerRadius: rem(12))
                            .strokeBorder(selection == style ? MuesliTheme.accentText : MuesliTheme.surfaceBorder,
                                          lineWidth: selection == style ? rem(2) : 1)
                            .allowsHitTesting(false)
                    }
                    .contentShape(RoundedRectangle(cornerRadius: rem(12)))
                }
                .featureTourTarget(style == .notch ? .recordingIndicatorStyle : nil)
                .buttonStyle(.plain)
                .accessibilityLabel(style.title)
                .accessibilityValue(selection == style ? "Selected" : "Not selected")
                .accessibilityHint(style.description)
                .accessibilityAddTraits(selection == style ? [.isSelected] : [])
            }
        }
        // Limit the adaptive grid to three cards; otherwise wide settings panes
        // reserve empty columns after Notch and make the choices look left-aligned.
        .frame(maxWidth: 3 * rem(210) + 2 * rem(12))
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

/// Resolution-independent previews: labels remain accessible native text, and
/// the resting mark uses the same renderer as the real Muesli indicator.
/// It is a picture inside Settings, so it follows the page zoom while the real indicator stays fixed.
struct RecordingIndicatorPreview: View {
    let style: RecordingIndicatorStyle
    var accent: Color = MuesliTheme.accent

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: rem(18)) {
                sample(active: false)
                sample(active: true)
            }
            .frame(width: rem(240), height: rem(200))
            .scaleEffect(min(1, geometry.size.width / rem(240)))
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(LinearGradient(colors: [Color(white: 0.64), Color(white: 0.76)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    private var logo: some View {
        Group {
            if let image = MenuBarIconRenderer.make(choice: "muesli") {
                Image(nsImage: image).resizable().scaledToFit()
            }
        }.frame(width: rem(22), height: rem(22)).foregroundStyle(.white)
    }

    private func bars(_ color: Color) -> some View {
        HStack(spacing: rem(3)) {
            ForEach(0..<5) { index in
                Capsule().fill(color).frame(width: rem(3), height: rem([9.0, 16, 21, 16, 9][index]))
            }
        }
    }

    private func sample(active: Bool) -> some View {
        VStack(spacing: rem(12)) {
            Text(active ? "Recording" : "At rest").font(MuesliTheme.font(size: 11)).foregroundStyle(.black.opacity(0.7))
            Group {
                if style == .notch {
                    notch(active: active)
                } else if !active && style == .minimal {
                    Capsule().fill(.black.opacity(0.4)).frame(width: rem(64), height: rem(5))
                        .frame(height: rem(34))
                } else {
                    HStack(spacing: rem(17)) {
                        if active {
                            Image(systemName: "xmark").font(.system(size: rem(10)))
                            bars(.white)
                            Image(systemName: "stop.fill").font(.system(size: rem(9)))
                        } else { logo }
                    }
                    .foregroundStyle(.white)
                    .frame(width: active ? rem(138) : rem(66), height: rem(34))
                    .background(active ? accent.opacity(0.85) : Color(white: 0.07), in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.75) }
                    .shadow(color: .black.opacity(0.22), radius: rem(5), y: rem(3))
                }
            }.frame(height: rem(36))
        }
    }

    private func notch(active: Bool) -> some View {
        HStack(spacing: 0) {
            if active {
                HStack(spacing: rem(4)) {
                    logo.frame(width: rem(16)).scaleEffect(0.7)
                    Text("Listening").font(MuesliTheme.font(size: 8))
                }.frame(width: rem(76))
            }
            Color.black.frame(width: rem(74))
            if active {
                HStack(spacing: rem(8)) {
                    bars(accent).scaleEffect(0.75)
                    Image(systemName: "xmark").font(.system(size: rem(8)))
                }.frame(width: rem(76))
            }
        }
        .foregroundStyle(.white)
        .frame(height: rem(30))
        .background(.black)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: rem(10), bottomTrailingRadius: rem(10)))
        .overlay {
            if active {
                UnevenRoundedRectangle(bottomLeadingRadius: rem(10), bottomTrailingRadius: rem(10))
                    .strokeBorder(accent.opacity(0.45), lineWidth: 0.7)
            }
        }
        .frame(width: rem(240), height: rem(30), alignment: .top)
        .background(.white.opacity(0.18))
    }
}
