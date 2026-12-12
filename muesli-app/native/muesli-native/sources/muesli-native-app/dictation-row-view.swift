// ───────────────────────────────────────────────────────────────
// MODULE: Dictation Row View
// ───────────────────────────────────────────────────────────────
// A dictation is one line of the Timeline and Dictations lists; this is what shows under that
// line: the whole text and the steps of a computer-use run.
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. DICTATION DETAILS
enum DictationDetailLogic {
    static func displayFinalStatus(_ status: String) -> String {
        switch status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "running": return "Running"
        case "interrupted": return "Interrupted"
        case "done": return "Done"
        case "timed_out", "timedout": return "Timed out"
        case "failed", "fail": return "Failed"
        case "confirm", "needsconfirmation", "needs_confirmation": return "Confirm"
        case "cancelled", "canceled": return "Cancelled"
        default: return status.capitalized
        }
    }

    static func statusColor(_ status: String) -> Color {
        switch status.lowercased() {
        case "done", "executed": return MuesliTheme.successText
        case "confirm", "needsconfirmation", "timed_out", "timedout": return MuesliTheme.warningText
        case "failed", "unsupported": return MuesliTheme.destructiveText
        default: return MuesliTheme.textTertiary
        }
    }
}

/// A dictation in full, and the steps of its computer-use run when it has one.
struct DictationDetailView: View {
    let record: DictationRecord

    private var isQuill: Bool { record.source == "quil" }

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            Text(record.rawText)
                .font(MuesliTheme.reading())
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineSpacing(rem(3))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let trace = record.computerUseTrace {
                Divider().opacity(MuesliTheme.opacityMedium)
                VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                    ForEach(trace.events) { event in
                        VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                            HStack(spacing: MuesliTheme.spacing8) {
                                if !isQuill {
                                    Text(event.step.map { "Step \($0)" } ?? "Run")
                                        .font(MuesliTheme.font(size: 11, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(MuesliTheme.textTertiary)
                                        .frame(width: rem(48), alignment: .leading)
                                }
                                Text(event.title)
                                    .font(MuesliTheme.captionMedium())
                                    .foregroundStyle(MuesliTheme.textSecondary)
                                if let status = ComputerUseTraceFormatter.displayStatus(for: event) {
                                    Text(status)
                                        .font(MuesliTheme.font(size: 11, weight: .medium))
                                        .foregroundStyle(DictationDetailLogic.statusColor(status))
                                }
                            }
                            Text(event.body)
                                .font(MuesliTheme.font(
                                    size: 12,
                                    weight: .regular,
                                    design: ["model_output", "quil_model"].contains(event.kind) ? .monospaced : .default
                                ))
                                .foregroundStyle(MuesliTheme.textPrimary)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, isQuill ? 0 : rem(56))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 3. ROW ACTION BUTTON
/// The quiet copy and delete control of a Vidshot row on the Vidshots page.
struct TimelineRowActionButton: View {
    let symbol: String
    let label: String
    let help: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: rem(12)))
                .foregroundStyle(color)
                .frame(width: rem(28), height: rem(28))
        }
        .buttonStyle(.muesli(.quiet))
        .help(help)
        .accessibilityLabel(label)
    }
}
