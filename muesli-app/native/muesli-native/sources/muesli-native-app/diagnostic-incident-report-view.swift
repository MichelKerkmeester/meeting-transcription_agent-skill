// ───────────────────────────────────────────────────────────────
// MODULE: Diagnostic Incident Report View
// ───────────────────────────────────────────────────────────────
import SwiftUI

struct DiagnosticIncidentReportView: View {
    let incident: DiagnosticIncident
    let onOpenIssue: () -> Void
    let onDismiss: () -> Void
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize

    private var isManualReport: Bool {
        incident.kind == .manualReport
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing20) {
            HStack(alignment: .top, spacing: MuesliTheme.spacing12) {
                Image(systemName: isManualReport ? "exclamationmark.bubble.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: rem(20), weight: .semibold))
                    .foregroundStyle(isManualReport ? MuesliTheme.accentText : MuesliTheme.warningText)
                VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                    Text(isManualReport ? "Report a Problem" : "Diagnostic Failure Detected")
                        .font(MuesliTheme.title3())
                        .foregroundStyle(MuesliTheme.textPrimary)
                    Text(isManualReport ? "\(AppIdentity.displayName) can prepare an anonymized GitHub issue for you to review before opening it." : "\(AppIdentity.displayName) detected a hard failure in \(incident.stage.rawValue). You can review the anonymized report before opening a GitHub issue.")
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !isManualReport {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                    diagnosticSummaryRow("Failure", value: incident.kind.title)
                    diagnosticSummaryRow("Stage", value: incident.stage.rawValue)
                    diagnosticSummaryRow("Model", value: incident.model)
                    diagnosticSummaryRow("Error", value: incident.errorDisplayIdentifier)
                    diagnosticSummaryRow("Meaning", value: incident.errorFingerprint.summary)
                }
                .padding(MuesliTheme.spacing12)
                .background(MuesliTheme.transcribing.opacity(MuesliTheme.opacitySubtle))
                .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
                .overlay(
                    RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                        .stroke(MuesliTheme.transcribing.opacity(MuesliTheme.opacityLight), lineWidth: 1)
                )
            }

            Text("Only allowlisted diagnostic categories and a random incident ID are included. No transcript, audio, meeting title, calendar title, clipboard contents, screen text, API keys, auth tokens, local file paths, raw error messages, raw logs, or database contents are included.")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView {
                Text(incident.issueBody)
                    .font(.system(size: rem(12), design: .monospaced))
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(MuesliTheme.spacing12)
            }
            .frame(minHeight: rem(240))
            .background(MuesliTheme.backgroundRaised)
            .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
            .overlay(
                RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                    .stroke(MuesliTheme.surfaceBorder, lineWidth: 1)
            )

            HStack {
                Spacer()
                Button("Not Now") {
                    onDismiss()
                }
                Button("Open GitHub Issue") {
                    onOpenIssue()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(MuesliTheme.spacing24)
        .frame(minWidth: sheetSize(560, 460).width, idealWidth: sheetSize(640, 460).width,
               maxWidth: sheetSize(720, 460).width, minHeight: sheetSize(560, 460).height)
        .background(MuesliTheme.backgroundBase)
    }

    /// The sheet grows with the zoom as a window does, but stays inside the window that presents
    /// it, falling back to the screen when there is none. The base is in unzoomed points and is the
    /// size at actual size.
    private func sheetSize(_ width: CGFloat, _ height: CGFloat) -> CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: width, height: height),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: NSScreen.main?.visibleFrame.size,
                                                presenting: presentingContentSize)
    }

    @ViewBuilder
    private func diagnosticSummaryRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing12) {
            Text(label)
                .font(MuesliTheme.captionMedium())
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: rem(56), alignment: .leading)
            Text(value)
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textSecondary)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
    }
}
