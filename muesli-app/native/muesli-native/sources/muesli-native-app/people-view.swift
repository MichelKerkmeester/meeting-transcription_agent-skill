// ───────────────────────────────────────────────────────────────
// MODULE: People View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. PEOPLE VIEW
struct PeopleView: View {
    let appState: AppState
    let controller: MuesliController
    @State private var model: PeopleViewModel
    @State private var presentationCatalog = SettingsPresentationCatalog()
    @State private var showBackfillReview = false
    @State private var undoFailedBatchID: String?

    init(appState: AppState, controller: MuesliController) {
        self.appState = appState
        self.controller = controller
        _model = State(initialValue: PeopleViewModel(controller: controller))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
                header
                switchesSection
                if let person = model.selectedPerson {
                    PersonVoiceDetailView(person: person, model: model, onBack: {
                        Task { await model.select(personID: nil) }
                    })
                } else {
                    peopleSection
                    unnamedSection
                    reviewSection
                    calibrationSection
                    ForgetAllVoicesButton(model: model)
                }
                if let message = model.errorMessage {
                    SettingsNote(message, tone: .error)
                }
            }
            .padding(.horizontal, MuesliTheme.spacing32)
            .padding(.top, MuesliTheme.pageTop)
            .padding(.bottom, MuesliTheme.spacing32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(MuesliTheme.backgroundBase)
        .environment(\.muesliSettingDefinitions, presentationCatalog.definitions(for: controller))
        .task {
            await model.reload()
        }
        .task {
            await model.followNameChanges()
        }
        .onChange(of: model.people) { _, _ in
            Task { await model.loadCalibration(margin: appState.config.speakerMatchMargin) }
        }
        .sheet(isPresented: $showBackfillReview, onDismiss: {
            Task { await model.reload() }
        }) {
            reviewSheet
        }
    }

    // MARK: - 3. SECTIONS

    private var header: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            Text("People")
                .font(MuesliTheme.title1())
                .foregroundStyle(MuesliTheme.textPrimary)
            SettingsNote("Voices this Mac remembers, so speakers in your meetings can be named.")
        }
    }

    private var switchesSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Speaker names")
            // These rows render the Settings definitions, so a change here writes the same
            // config field as the Settings page rather than a second copy of it.
            card {
                ForEach(Array(PeopleViewModel.switches.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Divider().background(MuesliTheme.surfaceBorder)
                    }
                    SettingsRow(label: item.label, description: item.description, controlWidth: nil) {
                        MuesliSettingControl(controller: controller, id: item.id)
                    }
                }
            }
        }
    }

    private var peopleSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Voices")
            // A read that failed has no people to show, so the error note below carries that state
            // instead of an empty-state text that would read as a real answer.
            if !model.hasLoaded && model.loadFailed {
                EmptyView()
            } else if !model.hasLoaded {
                ProgressView()
                    .controlSize(.small)
            } else if model.people.isEmpty {
                SettingsNote(emptyVoicesNote)
            } else {
                card {
                    ForEach(Array(model.people.enumerated()), id: \.element.id) { index, person in
                        if index > 0 {
                            Divider().background(MuesliTheme.surfaceBorder)
                        }
                        personRow(person)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var unnamedSection: some View {
        if !model.unnamedVoices.isEmpty {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
                SettingsSectionHeading(title: "Unnamed voices")
                SettingsNote("Name a voice from its speaker label in the meeting.")
                if model.unnamedTruncated {
                    SettingsNote("Showing the \(PeopleViewModel.unnamedVoiceLimit) most recent.")
                }
                card {
                    ForEach(Array(model.unnamedVoices.enumerated()), id: \.element.id) { index, voice in
                        if index > 0 {
                            Divider().background(MuesliTheme.surfaceBorder)
                        }
                        unnamedRow(voice)
                    }
                }
            }
        }
    }

    private var reviewSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Older meetings")
            card {
                SettingsRow(
                    label: "Review older meetings",
                    description: "Listens again to meetings with a kept recording and suggests names from stored voices. Nothing is named until you accept it.",
                    controlWidth: nil
                ) {
                    Button("Review…") { showBackfillReview = true }
                        .buttonStyle(.muesli(.secondary))
                }
                if lastReview != nil {
                    Divider().background(MuesliTheme.surfaceBorder)
                    lastReviewRow
                }
            }
        }
    }

    /// A failed undo speaks for its own review only, so a later review's row starts without it.
    static func showsUndoFailure(failedBatchID: String?, shownBatchID: String?) -> Bool {
        guard let failedBatchID else { return false }
        return failedBatchID == shownBatchID
    }

    /// A review outlives its sheet, so the page offers its undo where the review started.
    @ViewBuilder
    private var lastReviewRow: some View {
        SettingsRow(
            label: "Undo last review",
            description: "Removes the names the last review wrote, including the ones you accepted, and drops the rejections it recorded.",
            controlWidth: nil
        ) {
            Button("Undo") {
                undoFailedBatchID = nil
                let batchID = lastReview?.report.batchID
                Task {
                    let undone = await SpeakerBackfillLastReviews.shared.undo(
                        for: lastReviewDatabaseURL,
                        config: controller.config
                    )
                    if undone {
                        await model.reload()
                    } else {
                        undoFailedBatchID = batchID
                    }
                }
            }
            .buttonStyle(.muesli(.destructiveTinted))
        }
        if Self.showsUndoFailure(failedBatchID: undoFailedBatchID, shownBatchID: lastReview?.report.batchID) {
            Text("The review could not be undone.")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.destructiveText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var calibrationSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Calibration")
            card {
                switch model.calibrationCard {
                case .table(let summary):
                    VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                        SettingsNote("From \(summary.sampleCount) confirmed samples in \(summary.meetingCount) meetings. Each meeting is held out once and named from the others, so the rates show how each threshold would name a new meeting.")
                        calibrationGrid(summary.rows)
                        SettingsNote("The highlighted row is the current automatic naming threshold. Rates count samples, never names.")
                    }
                case .loading:
                    ProgressView()
                        .controlSize(.small)
                case .failed:
                    SettingsNote(PeopleViewModel.emptyCalibrationNote(failed: true))
                case .tooFew:
                    SettingsNote(PeopleViewModel.emptyCalibrationNote(failed: false))
                }
            }
        }
    }

    private var reviewSheet: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing16) {
            ScrollView {
                SpeakerBackfillReviewView(controller: controller)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("Done") { showBackfillReview = false }
                    .buttonStyle(.muesli(.primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(MuesliTheme.spacing24)
        .frame(minWidth: 480, idealWidth: 560, minHeight: 420, idealHeight: 520)
        .background(MuesliTheme.backgroundBase)
    }

    // MARK: - 4. HELPERS

    // The undo a page offers belongs to the last review filed for this database, because a
    // newer finished review replaces the entry the earlier one left.
    private var lastReview: SpeakerBackfillLastReviews.Entry? {
        SpeakerBackfillLastReviews.shared.entry(for: lastReviewDatabaseURL)
    }

    private var lastReviewDatabaseURL: URL {
        controller.speakerIdentityStore.resolvedDatabaseURL
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(MuesliTheme.spacing16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MuesliTheme.backgroundRaised)
            .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
            .overlay {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }

    private func personRow(_ person: PersonWithVoice) -> some View {
        Button {
            Task { await model.select(personID: person.personID) }
        } label: {
            HStack(spacing: MuesliTheme.spacing12) {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                    Text(person.displayName)
                        .font(MuesliTheme.body())
                        .foregroundStyle(MuesliTheme.textPrimary)
                        .lineLimit(1)
                    Text("\(samplesText(person.sampleCount)) · last heard \(person.lastHeardAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .foregroundStyle(MuesliTheme.textTertiary)
            }
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(person.displayName), \(samplesText(person.sampleCount))")
    }

    private func unnamedRow(_ voice: UnnamedVoiceRow) -> some View {
        HStack(spacing: MuesliTheme.spacing12) {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                Text(voice.meetingTitle)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                Text("\(voice.speakerLabel) · \(voice.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Button("Open meeting") {
                controller.showMeetingDocument(id: voice.meetingID)
            }
            .buttonStyle(.muesli(.secondary))
        }
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private var emptyVoicesNote: String {
        guard appState.config.speakerVoiceMemoryEnabled else {
            return "Voice memory is off. Turn on Remember voices above to keep voice samples."
        }
        return "No voices yet. Use Who is this on a speaker label in a meeting, and voice memory keeps a sample to recognize that person later."
    }

    private func samplesText(_ count: Int) -> String {
        count == 1 ? "1 voice sample" : "\(count) voice samples"
    }

    private func calibrationGrid(_ rows: [SpeakerThresholdCalibration.Row]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: MuesliTheme.spacing16, verticalSpacing: MuesliTheme.spacing4) {
            GridRow {
                headerCell("Threshold")
                headerCell("Right")
                headerCell("Wrong")
                headerCell("No name")
            }
            ForEach(rows, id: \.threshold) { row in
                calibrationRow(row)
            }
        }
    }

    private func calibrationRow(_ row: SpeakerThresholdCalibration.Row) -> some View {
        let current = abs(row.threshold - Float(appState.config.speakerAutoNameSimilarity)) <= 0.001
        return GridRow {
            calibrationCell(String(format: "%.2f", row.threshold), current: current)
            calibrationCell(percent(row.rightRate), current: current)
            calibrationCell(percent(row.wrongRate), current: current)
            calibrationCell(percent(row.unnamedRate), current: current)
        }
    }

    private func headerCell(_ text: String) -> some View {
        Text(text)
            .font(MuesliTheme.captionMedium())
            .foregroundStyle(MuesliTheme.textSecondary)
    }

    private func calibrationCell(_ text: String, current: Bool) -> some View {
        Text(text)
            .font(MuesliTheme.callout())
            .foregroundStyle(current ? MuesliTheme.accentText : MuesliTheme.textPrimary)
            .monospacedDigit()
    }

    private func percent(_ rate: Double) -> String {
        "\(Int((rate * 100).rounded())) %"
    }
}
