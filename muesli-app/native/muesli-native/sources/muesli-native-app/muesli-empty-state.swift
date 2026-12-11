// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Empty State
// ───────────────────────────────────────────────────────────────
import SwiftUI

/// The one empty state of the main window: a glyph, a primary title, one secondary line and an optional action.
struct MuesliEmptyState<Action: View>: View {
    let symbol: String
    let title: String
    let detail: String?
    let action: Action

    init(symbol: String, title: String, detail: String? = nil, @ViewBuilder action: () -> Action) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.action = action()
    }

    var body: some View {
        VStack(spacing: MuesliTheme.spacing12) {
            Image(systemName: symbol)
                .font(.system(size: rem(28), weight: .regular))
                .foregroundStyle(MuesliTheme.textTertiary)

            Text(title)
                .font(MuesliTheme.title3())
                .foregroundStyle(MuesliTheme.textPrimary)

            if let detail {
                Text(detail)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: rem(320))
                    .fixedSize(horizontal: false, vertical: true)
            }

            action
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

extension MuesliEmptyState where Action == EmptyView {
    init(symbol: String, title: String, detail: String? = nil) {
        self.init(symbol: symbol, title: title, detail: detail) { EmptyView() }
    }
}
