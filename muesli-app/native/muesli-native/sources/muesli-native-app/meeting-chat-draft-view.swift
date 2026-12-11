// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Chat Draft View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import AIElementsSwift
import MuesliCore

struct MeetingChatDraftView: View {
    let turn: MeetingChatTurn
    let onSave: (String) -> Void
    @State private var text: String
    @Environment(\.dismiss) private var dismiss
    init(turn: MeetingChatTurn, onSave: @escaping (String) -> Void) {
        self.turn = turn; self.onSave = onSave
        _text = State(initialValue: turn.editableDraft ?? turn.originalAnswer ?? "")
    }
    var body: some View {
        VStack(alignment: .leading, spacing: rem(16)) {
            Label { Text("Edit draft") } icon: { AIIcon(.squarePen, size: rem(16)) }.font(MuesliTheme.title2())
            Text("The original answer and its source references are preserved.").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
            TextEditor(text: $text).font(MuesliTheme.reading()).scrollContentBackground(.hidden)
                .padding(rem(12)).frame(minHeight: rem(320)).background(MuesliTheme.backgroundDeep, in: RoundedRectangle(cornerRadius: rem(10)))
                .accessibilityLabel("Editable answer draft")
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button { onSave(text); dismiss() } label: {
                    Text("Save draft").font(MuesliTheme.font(size: 12, weight: .semibold)).padding(.horizontal, MuesliTheme.spacing12).frame(minHeight: rem(28))
                }.buttonStyle(.muesli(.primary)).keyboardShortcut("s", modifiers: .command)
            }
        }.padding(rem(24)).frame(width: rem(650))
    }
}
