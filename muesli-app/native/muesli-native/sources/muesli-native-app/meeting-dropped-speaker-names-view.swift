// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Dropped Speaker Names View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. MEETING DROPPED SPEAKER NAMES MODEL

/// The confirmed people a re-transcription could not place on any label of the new transcript, and
/// the unnamed labels a reader can hand each of them.
///
/// A dropped name carries a person and nothing else: the print that proved it does not survive the
/// new transcript, so a reader resolves each row. The labels come from that transcript, so the
/// model never holds a print or an embedding.
@MainActor
@Observable
final class MeetingDroppedSpeakerNamesModel {
    /// Both fields are read off the main actor, so the reply carries plain values only.
    private struct Snapshot: Sendable {
        let entries: [DroppedSpeakerName]
        let labelOptions: [String]
    }

    let meetingID: Int64
    private let transcript: String
    private let url: URL
    private(set) var entries: [DroppedSpeakerName] = []
    private(set) var labelOptions: [String] = []
    private(set) var errorMessage: String?

    init(meetingID: Int64, transcript: String, databaseURL: URL) {
        self.meetingID = meetingID
        self.transcript = transcript
        self.url = databaseURL
    }

    /// A model whose first read is already done, so the list never renders empty first.
    static func loaded(
        meetingID: Int64,
        transcript: String,
        controller: MuesliController
    ) async -> MeetingDroppedSpeakerNamesModel {
        let model = MeetingDroppedSpeakerNamesModel(
            meetingID: meetingID,
            transcript: transcript,
            databaseURL: controller.speakerIdentityStore.resolvedDatabaseURL
        )
        await model.reload()
        return model
    }

    /// Re-reads the dropped names and their label choices. A failed read keeps what is on screen.
    func reload() async {
        let meetingID = self.meetingID
        let transcript = self.transcript
        let url = self.url
        let snapshot = await Task.detached(priority: .userInitiated) { () -> Snapshot? in
            do {
                let entries = try DictationStore(databaseURL: url)
                    .droppedSpeakerNames(meetingID: meetingID)
                // A label that already carries a name keeps it, so this list never rewrites a name.
                let named = try DictationStore(databaseURL: url)
                    .speakerDisplayNames(meetingID: meetingID)
                // A reserved label names a channel or an unknown voice, so it cannot take a person.
                let labelOptions = SpeakerIdentityCapture.transcriptLabels(in: transcript)
                    .filter {
                        SpeakerNameLayer.isGenericSpeakerLabel($0)
                            && !SpeakerVoiceprintMatcher.reservedLabels.contains($0)
                            && named[$0] == nil
                    }
                    .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
                return Snapshot(entries: entries, labelOptions: labelOptions)
            } catch {
                return nil
            }
        }.value
        guard let snapshot else {
            errorMessage = "Unmatched names could not be loaded."
            return
        }
        entries = snapshot.entries
        labelOptions = snapshot.labelOptions
        errorMessage = nil
    }

    /// Drops one row. A name the saved transcript already wrote is left untouched.
    func dismiss(personID: String) async {
        let meetingID = self.meetingID
        let url = self.url
        let saved = await Task.detached(priority: .userInitiated) { () -> Bool in
            do {
                try DictationStore(databaseURL: url)
                    .dismissDroppedSpeakerName(meetingID: meetingID, personID: personID)
                return true
            } catch {
                return false
            }
        }.value
        await reload()
        // A successful reload clears the message, so a failed change is reported after it.
        if !saved {
            errorMessage = "That change could not be saved."
        }
    }

    /// Names applied elsewhere in the meeting view reach this list at once.
    func offeredLabels(using speakerNames: MeetingSpeakerNamesModel) -> [String] {
        guard speakerNames.meetingID == meetingID else { return [] }
        return labelOptions.filter { speakerNames.names[$0] == nil }
    }

    /// Hands one dropped person a label of the current transcript, through the same write the
    /// speaker rows use, so one assignment covers both lists. A names model of another meeting
    /// is never written through, so a switch between meetings cannot name a label elsewhere.
    /// A person another list named while this one was stale is gone after the reload, so one
    /// person never collects a second label.
    func reassign(
        personID: String,
        label: String,
        using speakerNames: MeetingSpeakerNamesModel
    ) async {
        guard speakerNames.meetingID == meetingID else { return }
        await reload()
        guard entries.contains(where: { $0.personID == personID }) else { return }
        guard offeredLabels(using: speakerNames).contains(label) else { return }
        await speakerNames.assign(label: label, personID: personID)
        await reload()
    }
}

// MARK: - 3. MEETING DROPPED SPEAKER NAMES LIST

/// The people a re-transcription lost, each waiting for a label or a dismissal.
struct MeetingDroppedSpeakerNamesList: View {
    let model: MeetingDroppedSpeakerNamesModel
    let speakerNames: MeetingSpeakerNamesModel

    var body: some View {
        if model.entries.isEmpty && model.errorMessage == nil {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                Text("Not matched after re-transcription")
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                // One person appears once, because the store keys a dropped name on the person.
                ForEach(model.entries, id: \.personID) { entry in
                    row(for: entry)
                }
                if let message = model.errorMessage {
                    Text(message)
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.destructiveText)
                }
            }
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(for entry: DroppedSpeakerName) -> some View {
        let name = entry.displayName
        let labels = model.offeredLabels(using: speakerNames)
        return HStack(spacing: MuesliTheme.spacing8) {
            Text(name)
                .font(MuesliTheme.body())
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            Menu("Assign to…") {
                ForEach(labels, id: \.self) { label in
                    Button(label) {
                        Task {
                            await model.reassign(
                                personID: entry.personID,
                                label: label,
                                using: speakerNames
                            )
                        }
                    }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(labels.isEmpty)
            .accessibilityLabel("Assign \(name) to a speaker")
            Button {
                Task { await model.dismiss(personID: entry.personID) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: rem(10), weight: .semibold))
                    .frame(width: rem(28), height: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Dismiss")
            .accessibilityLabel("Dismiss \(name)")
        }
        .frame(minHeight: rem(28))
    }
}
