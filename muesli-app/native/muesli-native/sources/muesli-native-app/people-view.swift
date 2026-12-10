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
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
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
            Group {
                if let person = model.selectedPerson {
                    PersonVoiceDetailView(person: person, model: model, onBack: {
                        Task { await model.select(personID: nil) }
                    })
                } else {
                    overview
                }
            }
            .peoplePageColumn()
        }
        .background(MuesliTheme.backgroundBase)
        // A long list puts the end of the page out of sight, so an error stays pinned in view.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let message = pinnedErrorMessage {
                PeopleErrorNotice(message: message)
                    .peoplePageColumn(top: MuesliTheme.spacing8, bottom: MuesliTheme.spacing16)
                    .background(MuesliTheme.backgroundBase)
            }
        }
        .onChange(of: model.errorMessage) { _, message in
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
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

    /// The list ranks first; the settings that shape it follow below a rule.
    private var overview: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing32) {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
                header
                peopleSection
                unnamedSection
            }
            Divider().background(MuesliTheme.surfaceBorder)
            VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
                switchesSection
                reviewSection
                calibrationSection
                voiceDataSection
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            Text("People")
                .font(MuesliTheme.title1())
                .foregroundStyle(MuesliTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            SettingsNote("Voices this Mac remembers, so speakers in your meetings can be named.")
        }
    }

    private var switchesSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Speaker names")
            // These rows render the Settings definitions, so a change here writes the same
            // config field as the Settings page rather than a second copy of it.
            PeopleCard {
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
            HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing8) {
                SettingsSectionHeading(title: "Voices")
                Spacer(minLength: 0)
                if model.hasLoaded && !model.people.isEmpty {
                    Text(peopleCountText(model.people.count))
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .monospacedDigit()
                }
            }
            // A read that failed has no people to show, so the card carries the failure instead
            // of an empty-state text that would read as a real answer.
            if !model.hasLoaded && model.loadFailed {
                PeopleCard {
                    PeopleErrorLine(message: model.errorMessage ?? "Voices could not be loaded.")
                }
            } else if !model.hasLoaded {
                ProgressView()
                    .controlSize(MuesliTheme.controlSize(.small))
                    .padding(.leading, rem(2))
            } else if model.people.isEmpty {
                PeopleCard {
                    emptyVoices
                }
            } else {
                PeopleCard(inset: MuesliTheme.spacing8) {
                    ForEach(Array(model.people.enumerated()), id: \.element.id) { index, person in
                        if index > 0 {
                            Divider()
                                .background(MuesliTheme.surfaceBorder)
                                .padding(.leading, Self.rowTextInset)
                                .padding(.trailing, MuesliTheme.spacing8)
                        }
                        personRow(person)
                    }
                }
            }
        }
    }

    private var emptyVoices: some View {
        VStack(spacing: MuesliTheme.spacing16) {
            Image(systemName: "person.wave.2")
                .font(.system(size: rem(22), weight: .regular))
                .foregroundStyle(MuesliTheme.textSecondary)
                .frame(width: rem(56), height: rem(56))
                .background(MuesliTheme.backgroundBase, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge))
                .overlay {
                    RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge)
                        .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                }
                .accessibilityHidden(true)
            VStack(spacing: MuesliTheme.spacing8) {
                Text(appState.config.speakerVoiceMemoryEnabled ? "No voices yet" : "Voice memory is off")
                    .font(MuesliTheme.headline())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(emptyVoicesNote)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if appState.config.speakerVoiceMemoryEnabled {
                    Text("An agent can name speakers too, with muesli-cli speakers assign.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: rem(440))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MuesliTheme.spacing24)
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
                PeopleCard {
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
            PeopleCard {
                SettingsRow(
                    label: "Review older meetings",
                    description: "Listens again to meetings with a kept recording and suggests names from stored voices. Nothing is named until you accept it.",
                    controlWidth: nil
                ) {
                    Button { showBackfillReview = true } label: { PeopleActionLabel("Review…") }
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
            Button {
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
            } label: {
                PeopleActionLabel("Undo")
            }
            .buttonStyle(.muesli(.destructiveTinted))
        }
        if Self.showsUndoFailure(failedBatchID: undoFailedBatchID, shownBatchID: lastReview?.report.batchID) {
            PeopleErrorLine(message: "The review could not be undone.")
                .padding(.bottom, MuesliTheme.spacing4)
        }
    }

    private var calibrationSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Calibration")
            PeopleCard {
                switch model.calibrationCard {
                case .table(let summary):
                    VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
                        SettingsNote("From \(summary.sampleCount) confirmed samples in \(summary.meetingCount) meetings. Each meeting is held out once and named from the others, so the rates show how each threshold would name a new meeting.")
                        calibrationGrid(summary.rows)
                        SettingsNote("The row marked Current is the automatic naming threshold. Rates count samples, never names.")
                    }
                case .loading:
                    ProgressView()
                        .controlSize(MuesliTheme.controlSize(.small))
                case .failed:
                    SettingsNote(PeopleViewModel.emptyCalibrationNote(failed: true))
                case .tooFew:
                    SettingsNote(PeopleViewModel.emptyCalibrationNote(failed: false))
                }
            }
        }
    }

    /// The destructive action closes the page in its own card, with what it deletes in view.
    private var voiceDataSection: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            SettingsSectionHeading(title: "Voice data")
            PeopleCard {
                SettingsRow(
                    label: "Stored voices",
                    description: "Every voice sample, automatic speaker name and rejection on this Mac. Names you confirmed, meetings and transcripts stay when you forget them.",
                    controlWidth: nil
                ) {
                    ForgetAllVoicesButton(model: model)
                }
            }
        }
    }

    /// The review sheet's minimum and ideal sizes, capped to the window that presents it and to the
    /// screen. The bases are in unzoomed points.
    private var reviewSheetMinimum: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: 480, height: 420),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: NSScreen.main?.visibleFrame.size,
                                                presenting: presentingContentSize)
    }

    private var reviewSheetIdeal: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: 560, height: 520),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: NSScreen.main?.visibleFrame.size,
                                                presenting: presentingContentSize)
    }

    private var reviewSheet: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing16) {
            ScrollView {
                SpeakerBackfillReviewView(controller: controller)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button { showBackfillReview = false } label: { PeopleActionLabel("Done") }
                    .buttonStyle(.muesli(.primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(MuesliTheme.spacing24)
        // The sheet grows with the zoom but stays inside the screen, so the top zoom steps
        // never push it past a laptop display. At 100% and below it keeps its base size.
        .frame(minWidth: reviewSheetMinimum.width, idealWidth: reviewSheetIdeal.width,
               minHeight: reviewSheetMinimum.height, idealHeight: reviewSheetIdeal.height)
        .background(MuesliTheme.backgroundBase)
    }

    // MARK: - 4. HELPERS

    /// Leading edge of a person's text: row inset, monogram and the gap after it.
    private static var rowTextInset: CGFloat { MuesliTheme.spacing8 + PeopleMonogram.size + MuesliTheme.spacing12 }

    // The undo a page offers belongs to the last review filed for this database, because a
    // newer finished review replaces the entry the earlier one left.
    private var lastReview: SpeakerBackfillLastReviews.Entry? {
        SpeakerBackfillLastReviews.shared.entry(for: lastReviewDatabaseURL)
    }

    private var lastReviewDatabaseURL: URL {
        controller.speakerIdentityStore.resolvedDatabaseURL
    }

    /// A failed first read already speaks inside the Voices card, so the pinned notice skips it.
    private var pinnedErrorMessage: String? {
        guard let message = model.errorMessage else { return nil }
        if model.selectedPerson == nil && !model.hasLoaded && model.loadFailed { return nil }
        return message
    }

    private func personRow(_ person: PersonWithVoice) -> some View {
        Button {
            Task { await model.select(personID: person.personID) }
        } label: {
            HStack(spacing: MuesliTheme.spacing12) {
                PeopleMonogram(name: person.displayName)
                VStack(alignment: .leading, spacing: rem(2)) {
                    Text(person.displayName)
                        .font(MuesliTheme.font(size: 14, weight: .medium))
                        .foregroundStyle(MuesliTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("Last heard \(person.lastHeardAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: MuesliTheme.spacing12)
                Text(samplesText(person.sampleCount))
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: rem(11), weight: .semibold))
                    .foregroundStyle(MuesliTheme.textTertiary)
            }
            .padding(.horizontal, MuesliTheme.spacing8)
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: rem(28), alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet, compresses: false))
        .accessibilityLabel("\(person.displayName), \(samplesText(person.sampleCount))")
        .accessibilityHint("Shows the voice samples")
    }

    private func unnamedRow(_ voice: UnnamedVoiceRow) -> some View {
        HStack(spacing: MuesliTheme.spacing12) {
            VStack(alignment: .leading, spacing: rem(2)) {
                Text(voice.meetingTitle)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                Text("\(voice.speakerLabel) · \(voice.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Button {
                controller.showMeetingDocument(id: voice.meetingID)
            } label: {
                PeopleActionLabel("Open meeting")
            }
            .buttonStyle(.muesli(.secondary))
        }
        .padding(.vertical, MuesliTheme.spacing8)
    }

    private var emptyVoicesNote: String {
        guard appState.config.speakerVoiceMemoryEnabled else {
            return "Turn on Remember voices under Speaker names to keep voice samples."
        }
        return "Use Who is this on a speaker label in a meeting, and voice memory keeps a sample to recognize that person later."
    }

    private func samplesText(_ count: Int) -> String {
        count == 1 ? "1 voice sample" : "\(count) voice samples"
    }

    private func peopleCountText(_ count: Int) -> String {
        count == 1 ? "1 person" : "\(count) people"
    }

    private func calibrationGrid(_ rows: [SpeakerThresholdCalibration.Row]) -> some View {
        Grid(alignment: .trailing, horizontalSpacing: MuesliTheme.spacing24, verticalSpacing: MuesliTheme.spacing4) {
            GridRow {
                headerCell("Threshold")
                    .gridColumnAlignment(.leading)
                headerCell("Right")
                headerCell("Wrong")
                headerCell("No name")
                Color.clear
                    .frame(width: 1, height: 1)
                    .gridColumnAlignment(.leading)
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
            // Ultra Dark draws accent text white, so the current row also carries a word.
            Text(current ? "Current" : "")
                .font(MuesliTheme.captionMedium())
                .foregroundStyle(MuesliTheme.accentText)
                .accessibilityHidden(!current)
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

// MARK: - 5. PAGE PIECES

extension View {
    /// The People page column: centered and capped at the reading measure, so rows keep their
    /// controls within reach of their labels in a wide window.
    func peoplePageColumn(top: CGFloat = MuesliTheme.pageTop, bottom: CGFloat = MuesliTheme.spacing32) -> some View {
        self
            .frame(maxWidth: MuesliTheme.readingWidth, alignment: .leading)
            .padding(.horizontal, MuesliTheme.pageInset)
            .padding(.top, top)
            .padding(.bottom, bottom)
            .frame(maxWidth: .infinity)
    }
}

/// The card every People section sits in, the same recipe as a Settings card.
struct PeopleCard<Content: View>: View {
    var inset: CGFloat = MuesliTheme.spacing16
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MuesliTheme.backgroundRaised)
            .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
            .overlay {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

/// A compact page action. The fixed width lines the actions of a card up on one edge.
struct PeopleActionLabel: View {
    static var width: CGFloat { rem(128) }
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(MuesliTheme.captionMedium())
            .lineLimit(1)
            .padding(.horizontal, MuesliTheme.spacing12)
            .frame(minWidth: Self.width, minHeight: rem(28))
    }
}

/// Initials in a neutral circle, so a long list has a shape to scan by.
struct PeopleMonogram: View {
    static var size: CGFloat { rem(32) }
    /// The person page header pairs the circle with a section title, so it uses the larger size.
    static var headerSize: CGFloat { rem(48) }
    let name: String
    var size: CGFloat = Self.size

    var body: some View {
        Text(initials)
            .font(size > Self.size ? MuesliTheme.headline() : MuesliTheme.captionMedium())
            .foregroundStyle(MuesliTheme.textSecondary)
            .frame(width: size, height: size)
            .background(MuesliTheme.surfacePrimary, in: Circle())
            .overlay { Circle().strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1) }
            .accessibilityHidden(true)
    }

    /// The first letter of the first two words; a name that is only an address or a number
    /// gives its first letter or digit.
    private var initials: String {
        let words = name.split(whereSeparator: { $0.isWhitespace })
        let letters = words.prefix(2).compactMap { word in word.first(where: { $0.isLetter || $0.isNumber }) }
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

/// An error line with an icon, so the state does not rest on its color.
struct PeopleErrorLine: View {
    let message: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MuesliTheme.spacing8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: rem(11), weight: .semibold))
                .accessibilityHidden(true)
            Text(message)
                .font(MuesliTheme.captionMedium())
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(MuesliTheme.destructiveText)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The pinned page error, opaque so the list scrolling under it never shows through.
struct PeopleErrorNotice: View {
    let message: String

    var body: some View {
        PeopleErrorLine(message: message)
            .padding(.horizontal, MuesliTheme.spacing16)
            .padding(.vertical, MuesliTheme.spacing12)
            .background {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .fill(MuesliTheme.backgroundBase)
                    .overlay {
                        RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                            .fill(MuesliTheme.recording.opacity(MuesliTheme.destructiveTintRest))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                    .strokeBorder(MuesliTheme.recording.opacity(0.2), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}
