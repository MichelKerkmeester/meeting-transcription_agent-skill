// ───────────────────────────────────────────────────────────────
// MODULE: Person Voice Detail View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. PERSON VOICE DETAIL VIEW

struct PersonVoiceDetailView: View {
    let person: PersonWithVoice
    let model: PeopleViewModel
    let onBack: () -> Void

    @State private var player = SpeakerSamplePlayer()
    @State private var playbackNotes: [Int64: String] = [:]
    @State private var sampleToDelete: PersonVoiceSample?
    @State private var confirmForget = false

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                Button {
                    player.stop()
                    onBack()
                } label: {
                    HStack(spacing: MuesliTheme.spacing4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: rem(11), weight: .semibold))
                        Text("People")
                            .font(MuesliTheme.captionMedium())
                    }
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .padding(.horizontal, MuesliTheme.spacing8)
                    .frame(minHeight: rem(28))
                }
                .buttonStyle(.muesli(.quiet))
                .padding(.leading, -MuesliTheme.spacing8)

                HStack(alignment: .center, spacing: MuesliTheme.spacing12) {
                    PeopleMonogram(name: person.displayName, size: PeopleMonogram.headerSize)
                    VStack(alignment: .leading, spacing: rem(2)) {
                        Text(person.displayName)
                            .font(MuesliTheme.title2())
                            .foregroundStyle(MuesliTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(sampleSummary)
                            .font(MuesliTheme.callout())
                            .foregroundStyle(MuesliTheme.textSecondary)
                    }
                }
            }

            // After a failed read the pinned page error speaks, so no heading stands over nothing.
            if !(model.samples.isEmpty && model.samplesFailed) {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                    SettingsSectionHeading(title: "Voice samples")
                    sampleList
                }
            }

            PeopleCard {
                SettingsRow(
                    label: "Stored voice",
                    description: "Every voice sample of this person, with the automatic names and rejections that came with them. Names you confirmed and transcripts stay when you forget it.",
                    controlWidth: nil
                ) {
                    Button { confirmForget = true } label: { PeopleActionLabel("Forget this voice") }
                        .buttonStyle(.muesli(.destructive))
                }
            }
        }
        .onDisappear { player.stop() }
        .confirmationDialog(
            "Delete this voice sample?",
            isPresented: deleteSamplePresented,
            presenting: sampleToDelete
        ) { sample in
            Button("Delete sample", role: .destructive) {
                if player.playingSampleID == sample.id {
                    player.stop()
                }
                Task { await model.deleteSample(id: sample.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The meeting and its transcript stay as they are.")
        }
        .confirmationDialog("Forget the voice of \(person.displayName)?", isPresented: $confirmForget) {
            Button("Forget voice", role: .destructive) {
                player.stop()
                Task {
                    let forgotten = await model.forgetVoices(personID: person.personID)
                    if forgotten { onBack() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deletes every stored voice sample of this person and the automatic speaker names and rejections that came with them. Names you confirmed and transcripts stay as they are.")
        }
    }

    private var sampleSummary: String {
        Self.sampleSummary(loaded: model.hasLoadedSamples, loadedCount: model.samples.count, personCount: person.sampleCount)
    }

    /// The count a list read proved, or the person's own count while no read has.
    static func sampleSummary(loaded: Bool, loadedCount: Int, personCount: Int) -> String {
        let count = loaded ? loadedCount : personCount
        return count == 1 ? "1 voice sample" : "\(count) voice samples"
    }

    private var deleteSamplePresented: Binding<Bool> {
        Binding(
            get: { sampleToDelete != nil },
            set: { presented in
                if !presented { sampleToDelete = nil }
            }
        )
    }

    // A failed read leaves the message to the parent page, and an unfinished read keeps the
    // spinner, so neither state claims the person has no samples. Every state sits in the same card,
    // so the page keeps its shape while the read lands.
    @ViewBuilder
    private var sampleList: some View {
        if !model.samples.isEmpty {
            PeopleCard {
                ForEach(model.samples) { sample in
                    // Rules separate rows only, so no rule closes the card.
                    if sample.id != model.samples.first?.id {
                        Divider().background(MuesliTheme.surfaceBorder)
                    }
                    sampleRow(sample)
                }
            }
        } else if model.samplesFailed {
            EmptyView()
        } else if model.hasLoadedSamples {
            PeopleCard {
                Text("No voice samples are stored for this person.")
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            PeopleCard {
                ProgressView()
                    .controlSize(MuesliTheme.controlSize(.small))
                    .accessibilityLabel("Loading voice samples")
            }
        }
    }

    private func sampleRow(_ sample: PersonVoiceSample) -> some View {
        HStack(alignment: .top, spacing: MuesliTheme.spacing12) {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                Text(sample.meetingTitle)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                Text("\(sample.speakerLabel) · \(speechText(sample.speechSeconds)) of speech · \(sample.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                if let note = playbackNotes[sample.id] {
                    Text(note)
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)

            playButton(for: sample)
            deleteButton(for: sample)
        }
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private func playButton(for sample: PersonVoiceSample) -> some View {
        let isPlaying = player.playingSampleID == sample.id
        return Button {
            if player.playingSampleID == sample.id {
                player.stop()
            } else {
                play(sample)
            }
        } label: {
            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                .font(.system(size: rem(12), weight: .semibold))
                .frame(width: rem(28), height: rem(28))
                .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .help(isPlaying ? "Stop sample" : "Play sample")
        .accessibilityLabel(isPlaying ? "Stop sample from \(sample.meetingTitle)" : "Play sample from \(sample.meetingTitle)")
    }

    private func deleteButton(for sample: PersonVoiceSample) -> some View {
        Button {
            sampleToDelete = sample
        } label: {
            Image(systemName: "trash")
                .font(.system(size: rem(12), weight: .semibold))
                .frame(width: rem(28), height: rem(28))
                .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .help("Delete this sample")
        .accessibilityLabel("Delete the sample from \(sample.meetingTitle)")
    }

    private func play(_ sample: PersonVoiceSample) {
        Task { @MainActor in
            let result = await player.play(
                sampleID: sample.id,
                recordingURL: sample.recordingURL,
                start: sample.sampleStart,
                end: sample.sampleEnd
            )
            // The player only says what the kept file allowed, so the row explains a refusal.
            switch result {
            case .ready:
                playbackNotes[sample.id] = nil
            case .missingRecording:
                playbackNotes[sample.id] = "The recording of this meeting is not kept, so this sample cannot play."
            case .unreadableRecording:
                playbackNotes[sample.id] = "The recording of this meeting could not be read."
            case .emptyRange:
                playbackNotes[sample.id] = "This sample has no playable range in the recording."
            case .couldNotStart:
                playbackNotes[sample.id] = "The sound output could not start, so this sample cannot play."
            case .superseded:
                break
            }
        }
    }

    private func speechText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        guard total >= 60 else { return "\(total) s" }
        let minutes = total / 60
        let remainder = total % 60
        return remainder == 0 ? "\(minutes) min" : "\(minutes) min \(remainder) s"
    }
}

// MARK: - 3. FORGET ALL VOICES BUTTON

struct ForgetAllVoicesButton: View {
    let model: PeopleViewModel

    @State private var confirm = false

    /// Whether the button is off for what the page could read.
    // After a failed read the empty lists prove nothing, so the button stays usable.
    static func isDisabled(loadFailed: Bool, peopleEmpty: Bool, unnamedEmpty: Bool) -> Bool {
        !loadFailed && peopleEmpty && unnamedEmpty
    }

    var body: some View {
        Button { confirm = true } label: { PeopleActionLabel("Forget all voices") }
            .buttonStyle(.muesli(.destructive))
            .disabled(Self.isDisabled(
                loadFailed: model.loadFailed,
                peopleEmpty: model.people.isEmpty,
                unnamedEmpty: model.unnamedVoices.isEmpty
            ))
            .confirmationDialog("Forget all voices?", isPresented: $confirm) {
                Button("Forget all voices", role: .destructive) {
                    Task { await model.forgetAllVoices() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Deletes every stored voice sample, automatic speaker name and rejection on this Mac. Names you confirmed, meetings, people and transcripts stay.")
            }
    }
}
