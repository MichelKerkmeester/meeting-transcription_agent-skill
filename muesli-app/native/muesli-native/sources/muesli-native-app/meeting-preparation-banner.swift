// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Preparation Banner
// ───────────────────────────────────────────────────────────────
import SwiftUI

struct MeetingPreparationBanner: View {
    let status: String?
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: MuesliTheme.spacing12) {
            ProgressView()
                .controlSize(MuesliTheme.controlSize(.small))
                .frame(width: rem(18), height: rem(18))
                .accessibilityLabel("Preparing transcription")

            VStack(alignment: .leading, spacing: rem(2)) {
                Text("Preparing transcription")
                    .font(MuesliTheme.font(size: 13, weight: .semibold))
                    .foregroundStyle(MuesliTheme.textPrimary)
                Text(status ?? "Meeting transcription will start shortly.")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: MuesliTheme.spacing12)

            Button(action: onCancel) {
                Label("Cancel", systemImage: "xmark.circle")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .padding(.horizontal, rem(8))
                    .frame(minHeight: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Cancel meeting preparation")
        }
        .padding(MuesliTheme.spacing12)
        .background(MuesliTheme.backgroundRaised)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }
}
