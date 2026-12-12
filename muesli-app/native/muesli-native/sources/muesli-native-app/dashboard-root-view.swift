// ───────────────────────────────────────────────────────────────
// MODULE: Dashboard Root View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. DASHBOARD WINDOW LAYOUT
enum DashboardWindowLayout {
    /// Narrow enough to sit beside a call window while preserving a useful
    /// notes editor when the sidebar is collapsed or hidden.
    ///
    /// Unzoomed: the SwiftUI root and the tests use these as they are, and the AppKit window
    /// minimum scales them through `minimumContentSize(factor:visible:)`.
    static let minimumContentWidth: CGFloat = 520
    static let minimumContentHeight: CGFloat = 600
    static let compactQuickNotesThreshold: CGFloat = 600
    static var baseContentSize: CGSize { CGSize(width: minimumContentWidth, height: minimumContentHeight) }

    /// The zoomed minimum, clamped to the screen. Never below the base, so it is the base at
    /// actual size and at every smaller step, on any screen.
    static func minimumContentSize(factor: CGFloat, visible: CGSize?) -> CGSize {
        MuesliZoomWindowSizing.contentSize(base: baseContentSize, factor: factor, visible: visible)
    }

    /// The breakpoint scales like a CSS media query in rem, so it compares in unzoomed points.
    static func usesCompactQuickNotes(width: CGFloat, hasOpenMeeting: Bool) -> Bool {
        hasOpenMeeting && width < rem(compactQuickNotesThreshold)
    }
}

// MARK: - 3. WINDOW SIZE ENVIRONMENT KEYS
private struct CompactQuickNotesEnvironmentKey: EnvironmentKey {
    static let defaultValue = false
}

private struct PresentingContentSizeEnvironmentKey: EnvironmentKey {
    static let defaultValue: CGSize? = nil
}

/// Carries the window content size from the layout reader up to the sheets presented outside it, so
/// every sheet in the window can read one value.
private struct WindowContentSizePreferenceKey: PreferenceKey {
    static let defaultValue: CGSize? = nil

    static func reduce(value: inout CGSize?, nextValue: () -> CGSize?) {
        value = nextValue() ?? value
    }
}

// MARK: - 4. ENVIRONMENT VALUES
extension EnvironmentValues {
    var usesCompactQuickNotes: Bool {
        get { self[CompactQuickNotesEnvironmentKey.self] }
        set { self[CompactQuickNotesEnvironmentKey.self] = newValue }
    }

    /// The content size of the window a sheet hangs from. A sheet is bounded by that window, which
    /// is often smaller than the screen, so a zoomed sheet sizes itself against this as well.
    /// Absent outside the dashboard, where the screen stays the only bound.
    var zoomPresentingContentSize: CGSize? {
        get { self[PresentingContentSizeEnvironmentKey.self] }
        set { self[PresentingContentSizeEnvironmentKey.self] = newValue }
    }
}

// MARK: - 5. DASHBOARD SIDEBAR PRESENTATION
@Observable
final class DashboardSidebarPresentation {
    var isCollapsed = false

    func toggle() {
        isCollapsed.toggle()
    }
}

// MARK: - 6. DASHBOARD CONTENT LAYOUT
/// The sidebar column and the detail beside it. The sidebar has one width and no drag handle,
/// so it is a plain stack rather than a split view: an AppKit split pane can end up narrower or
/// wider than the column it holds, and a fixed-width column centered in a narrower pane loses
/// the first letters of every row. Here the column is pinned to its leading edge and clipped,
/// so anything too wide can only run off its trailing side, behind a Raycast hairline.
struct DashboardContentLayout<SidebarContent: View, DetailContent: View>: View {
    let usesCompactQuickNotes: Bool
    var sidebarWidth: CGFloat = 240
    @ViewBuilder let sidebar: () -> SidebarContent
    @ViewBuilder let detail: () -> DetailContent

    var body: some View {
        HStack(spacing: 0) {
            if !usesCompactQuickNotes {
                sidebar()
                    .frame(width: sidebarWidth, alignment: .leading)
                    .frame(maxHeight: .infinity)
                    .clipped()
                Rectangle()
                    .fill(MuesliTheme.listHairline)
                    .frame(width: 1)
                    .accessibilityHidden(true)
            }

            detail()
                .environment(\.usesCompactQuickNotes, usesCompactQuickNotes)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(MuesliTheme.backgroundBase)
        }
        // The titlebar is see-through, so each column's background and the hairline between
        // them run up under it to the window's top edge; the controls stay below the titlebar.
        .background(alignment: .topLeading) {
            HStack(spacing: 0) {
                if !usesCompactQuickNotes {
                    MuesliTheme.backgroundDeep.frame(width: sidebarWidth)
                    MuesliTheme.listHairline.frame(width: 1)
                }
                MuesliTheme.backgroundBase
            }
            .ignoresSafeArea(.container, edges: .top)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - 7. DASHBOARD ROOT VIEW
struct DashboardRootView: View {
    let appState: AppState
    let controller: MuesliController
    @State private var featureTourTargetFrames: [FeatureTourTarget: CGRect] = [:]
    @State private var sidebarPresentation: DashboardSidebarPresentation
    @State private var windowContentSize: CGSize?
    @State private var meetingsChrome = MeetingsListChrome()

    init(
        appState: AppState,
        controller: MuesliController,
        sidebarPresentation: DashboardSidebarPresentation = DashboardSidebarPresentation()
    ) {
        self.appState = appState
        self.controller = controller
        _sidebarPresentation = State(initialValue: sidebarPresentation)
    }

    var sidebarView: SidebarView {
        SidebarView(
            appState: appState,
            controller: controller,
            isCollapsed: sidebarPresentation.isCollapsed,
            onToggleCollapsed: {
                withAnimation(.easeInOut(duration: 0.22)) {
                    sidebarPresentation.toggle()
                }
            }
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let usesCompactQuickNotes = DashboardWindowLayout.usesCompactQuickNotes(
                width: proxy.size.width,
                hasOpenMeeting: hasOpenMeeting
            )

            DashboardContentLayout(
                usesCompactQuickNotes: usesCompactQuickNotes,
                sidebarWidth: sidebarPresentation.isCollapsed ? rem(68) : rem(240)
            ) {
                sidebarView
            } detail: {
                VStack(spacing: 0) {
                    detailContent.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        bottomEdge
                    }
            }
            // The window a sheet hangs from is smaller than the screen at some point, so its size
            // travels up to the sheets that present outside this reader.
            .preference(key: WindowContentSizePreferenceKey.self, value: proxy.size)
        }
        .tint(MuesliTheme.accent)
        .frame(
            minWidth: DashboardWindowLayout.minimumContentWidth,
            minHeight: DashboardWindowLayout.minimumContentHeight
        )
        .onPreferenceChange(FeatureTourTargetPreferenceKey.self) { frames in
            guard FeatureTourFrameTracking.hasMeaningfulChange(
                from: featureTourTargetFrames,
                to: frames
            ) else { return }
            featureTourTargetFrames = frames
        }
        .onPreferenceChange(WindowContentSizePreferenceKey.self) { size in
            guard windowContentSize != size else { return }
            windowContentSize = size
        }
        .overlay {
            GeometryReader { proxy in
                if let invitation = appState.pendingFeatureTourInvitation {
                    FeatureTourInvitationView(
                        tour: invitation,
                        onAccept: { controller.acceptFeatureTourInvitation() },
                        onSkip: { controller.skipFeatureTourInvitation() }
                    )
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .zIndex(101)
                } else if let tour = appState.activeFeatureTour,
                          tour.steps.indices.contains(appState.featureTourStepIndex) {
                    let step = tour.steps[appState.featureTourStepIndex]
                    let globalRootFrame = proxy.frame(in: .global)
                    let targetFrame = step.target
                        .flatMap { featureTourTargetFrames[$0] }
                        .map {
                            $0.offsetBy(
                                dx: -globalRootFrame.minX,
                                dy: -globalRootFrame.minY
                            )
                        }
                    // Missing or not-yet-laid-out targets use the centered callout.
                    // Keep navigation available even for an empty meeting library.
                    FeatureTourOverlay(
                        tour: tour,
                        stepIndex: appState.featureTourStepIndex,
                        spotlightRect: targetFrame,
                        containerSize: proxy.size,
                        onBack: { controller.showPreviousFeatureTourStep() },
                        onNext: { controller.showNextFeatureTourStep() },
                        onDismiss: { controller.dismissFeatureTour() }
                    )
                    .zIndex(100)
                }
            }
        }
        .sheet(isPresented: Binding(get: { appState.globalSearchPresented },
                                    set: { appState.globalSearchPresented = $0 })) {
            GlobalSearchPanel(controller: controller, appState: appState)
        }
        .onChange(of: appState.selectedTab) { _, tab in
            if appState.activeFeatureTour == nil, let feature = NewFeature.sidebar(tab) {
                NewFeatureDiscovery.shared.markUsed(feature)
            }
        }
        .onChange(of: appState.focusSearchField) { _, focus in
            if focus {
                appState.focusSearchField = false
                appState.globalSearchPresented = true
            }
        }
        .alert(
            appState.contributionMilestonePrompt?.title ?? "muesli milestone",
            isPresented: Binding(
                get: { appState.contributionMilestonePrompt != nil },
                set: { if !$0 { controller.dismissContributionMilestonePrompt() } }
            )
        ) {
            if appState.contributionMilestonePrompt?.showGitHubStar == true {
                Button("Star on GitHub") {
                    controller.openContributionMilestoneAction(.githubStar)
                }
            }
            if appState.contributionMilestonePrompt?.showBuyMeCoffee == true {
                Button("Buy Me a Coffee") {
                    controller.openContributionMilestoneAction(.buyMeCoffee)
                }
            }
            if appState.contributionMilestonePrompt?.showTweetAboutMuesli == true {
                Button("Tweet about muesli") {
                    controller.openContributionMilestoneAction(.tweetAboutMuesli)
                }
            }
            if appState.contributionMilestonePrompt?.showPostOnLinkedIn == true {
                Button("Post about muesli on LinkedIn") {
                    controller.openContributionMilestoneAction(.postOnLinkedIn)
                }
            }
            Button("Later", role: .cancel) {
                controller.dismissContributionMilestonePrompt()
            }
        } message: {
            Text(appState.contributionMilestonePrompt?.message ?? "")
        }
        .onAppear {
            controller.recordContributionMilestonePromptSeen()
        }
        .onChange(of: appState.contributionMilestonePrompt?.id) { _, _ in
            controller.recordContributionMilestonePromptSeen()
        }
        .sheet(
            item: Binding<DiagnosticIncident?>(
                get: { appState.pendingDiagnosticIncident },
                set: { if $0 == nil { controller.dismissDiagnosticIncidentPrompt() } }
            )
        ) { incident in
            DiagnosticIncidentReportView(
                incident: incident,
                onOpenIssue: { controller.openDiagnosticIncidentIssue(incident) },
                onDismiss: { controller.dismissDiagnosticIncidentPrompt() }
            )
        }
        .font(MuesliTheme.body())
        // At actual size this is `.regular`, the environment default, so nothing changes there.
        .controlSize(MuesliTheme.controlSize(.regular))
        // Applied last so every sheet in the window sees it, including those presented outside the
        // layout reader that measures the window.
        .environment(\.zoomPresentingContentSize, windowContentSize)
    }

    private var bottomEdgeLayout: (composer: MeetingsBottomEdge.Composer, showsActionBar: Bool) {
        MeetingsBottomEdge.layout(
            tab: appState.selectedTab,
            navigation: appState.meetingsNavigationState,
            searchActive: appState.isSearchActive,
            showsPeople: meetingsChrome.showsPeople,
            chatPanelOpen: meetingsChrome.chatPanelOpen,
            documentOpen: showsMeetingDocument
        )
    }

    /// The composer and, on the list screens and a meeting page, the action bar under it.
    @ViewBuilder
    private var bottomEdge: some View {
        let layout = bottomEdgeLayout
        let collapsed = layout.composer == .collapsed
        let floats = layout.composer.floats
        VStack(spacing: 0) {
            // One structural location across every destination preserves the native editor,
            // draft, selection and undo stack while browsing. Folding it away and floating it as
            // a panel only change its frame and chrome, never its place in the tree, so a draft
            // survives the panel closing and the move between the list and a meeting.
            if layout.composer != .none {
                MeetingChatView(appState: appState, controller: controller,
                                coordinator: controller.meetingChatCoordinator, docked: true,
                                focusRequest: meetingsChrome.chatFocusRequest,
                                onEscape: floats ? { meetingsChrome.closeChatPanel() } : nil)
                    .id(appState.privateMode)
                    .frame(height: collapsed ? 0 : nil)
                    .clipped()
                    .padding(floats ? rem(6) : 0)
                    .background(MuesliTheme.backgroundRaised.opacity(floats ? 1 : 0),
                                in: RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge))
                    .overlay {
                        RoundedRectangle(cornerRadius: MuesliTheme.cornerLarge)
                            .strokeBorder(MuesliTheme.borderStrong.opacity(floats ? 1 : 0), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                    .shadow(color: .black.opacity(floats ? 0.45 : 0), radius: rem(18), y: rem(8))
                    .frame(maxWidth: floats ? rem(MeetingsBottomEdge.panelWidth) : .infinity)
                    .fixedSize(horizontal: false, vertical: floats)
                    .padding(.trailing, floats ? rem(8) : 0)
                    .padding(.bottom, floats ? rem(6) : 0)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // Zero height in the inset, drawn upward from the bar: the panel floats over
                    // the page instead of taking room from it.
                    .frame(height: floats ? 0 : nil, alignment: .bottom)
                    .allowsHitTesting(!collapsed)
                    .accessibilityHidden(collapsed)
                    .zIndex(1)
            }
            if layout.showsActionBar, let bar = meetingsChrome.bar {
                MuesliActionBar(
                    title: bar.title,
                    detail: bar.detail,
                    toast: bar.toast,
                    notice: barNotice.map { AnyView(ActivityNoticeView(notice: $0, appState: appState, controller: controller)) },
                    secondaryLabel: bar.secondaryLabel,
                    secondaryShortcut: bar.secondaryShortcut,
                    onSecondary: { meetingsChrome.secondaryRequest &+= 1 },
                    primaryLabel: bar.primaryLabel,
                    onPrimary: { meetingsChrome.primaryRequest &+= 1 },
                    onAsk: { meetingsChrome.toggleChatPanel() },
                    onActions: { meetingsChrome.actionsRequest &+= 1 }
                )
            }
        }
    }

    /// The invitation the Timeline and Dictations bars carry; none over a meeting page.
    private var barNotice: ActivityNotice? {
        guard !showsMeetingDocument, !appState.isSearchActive else { return nil }
        return ActivityNotice.current(tab: appState.selectedTab,
                                      formattingInvited: ActivityNotice.formattingInvited(appState.config),
                                      syncInvited: ActivityNotice.syncInvited(appState.config))
    }

    /// True while the window shows a meeting page, whichever screen opened it.
    private var showsMeetingDocument: Bool {
        guard case .document = appState.meetingsNavigationState else { return false }
        if appState.isSearchActive { return true }
        if appState.selectedTab == .timeline { return appState.meetingDetailReturnDestination == .timeline }
        return appState.selectedTab == .meetings
    }

    private var hasOpenMeeting: Bool {
        if case .document = appState.meetingsNavigationState {
            return true
        }
        return false
    }

    @ViewBuilder
    private var detailContent: some View {
        if appState.isSearchActive,
           case .document(let id) = appState.meetingsNavigationState {
            MeetingDetailView(
                meeting: appState.selectedMeeting,
                controller: controller,
                appState: appState,
                onBack: {
                    appState.meetingsNavigationState = .browser
                    appState.selectedMeetingID = nil
                    appState.selectedMeetingRecord = nil
                },
                backLabel: "Back to Search",
                chrome: meetingsChrome
            )
            .id(id)
        } else if appState.selectedTab == .timeline,
                  appState.meetingDetailReturnDestination == .timeline,
                  case .document(let id) = appState.meetingsNavigationState {
            MeetingDetailView(
                meeting: appState.selectedMeeting,
                controller: controller,
                appState: appState,
                onBack: { controller.showTimelineHome() },
                backLabel: "Back to Timeline",
                chrome: meetingsChrome
            )
            .id(id)
        } else if appState.isSearchActive {
            SearchResultsView(appState: appState, controller: controller)
        } else {
            switch appState.selectedTab {
            case .timeline:
                TimelineView(appState: appState, controller: controller, chrome: meetingsChrome)
            case .timeTurner:
                TimeTurnerPage(appState: appState, controller: controller)
            case .dictations:
                DictationsView(appState: appState, controller: controller, chrome: meetingsChrome)
            case .vidshots:
                VidshotsPage(appState: appState, controller: controller)
            case .insights:
                InsightsView(
                    initialSection: appState.insightsInitialSection,
                    loadSnapshot: { range in try await controller.insightsSnapshot(range: range) },
                    loadCuriosity: { range, now in
                        try await controller.insightsWordsBeforeCodeSwitch(range: range, now: now)
                    },
                    onBack: { controller.closeInsights() },
                    backLabel: appState.insightsBackLabel
                )
            case .meetings:
                MeetingsView(appState: appState, controller: controller, chrome: meetingsChrome)
            case .meetingChat:
                ChatTerminalPage(appState: appState, controller: controller)
            case .people:
                PeopleView(appState: appState, controller: controller)
            case .dictionary:
                DictionaryView(appState: appState, controller: controller)
            case .models:
                ModelsView(appState: appState, controller: controller)
            case .shortcuts:
                ShortcutsView(appState: appState, controller: controller)
            case .settings:
                SettingsView(appState: appState, controller: controller)
            case .about:
                AboutView(
                    appState: appState,
                    analyticsControl: MuesliSettingControl(controller: controller, id: "disable_anonymous_analytics")
                        .environment(\.muesliSettingDefinitions, [controller.anonymousAnalyticsDefinition()]),
                    onShare: { controller.openContributionSidebarShare($0) },
                    onOpenManualDiagnosticReport: { controller.openManualDiagnosticReport() },
                    onSetAutomaticDiagnosticIssuePrompts: { controller.setAutomaticDiagnosticIssuePrompts($0) }
                )
            }
        }
    }
}
