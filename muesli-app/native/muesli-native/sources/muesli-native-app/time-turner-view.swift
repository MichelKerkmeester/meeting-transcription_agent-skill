// ───────────────────────────────────────────────────────────────
// MODULE: Time Turner View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import AppKit
import AVFoundation
import ImageIO
import MuesliCore

// MARK: - 2. TIME TURNER EMPTY STATE
private struct TimeTurnerEmptyState: View {
    let title: String
    let symbol: String
    let detail: String

    var body: some View {
        VStack(spacing: MuesliTheme.spacing12) {
            Image(systemName: symbol)
                .font(.system(size: rem(28), weight: .regular))
                .foregroundStyle(MuesliTheme.textSecondary)
            Text(title).font(MuesliTheme.title2()).foregroundStyle(MuesliTheme.textPrimary)
            Text(detail).font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(MuesliTheme.spacing24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 3. MEMORY PREVIEW CACHE
@MainActor enum MemoryPreviewCache {
    static let images: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        cache.countLimit = 80
        return cache
    }()

    /// The identity of one decoded preview. The budget is part of it, so an image decoded for a
    /// smaller window is never served for a larger one, and each zoom step decodes its own size.
    nonisolated static func key(path: String, frameIndex: Int?, budget: CGFloat) -> NSString {
        "\(path):\(frameIndex ?? -1):\(budget)" as NSString
    }
}

// MARK: - 4. MEMORY IMAGE VIEW
struct MemoryImageView: View {
    let item: VisualMemoryItem
    let memory: VisualMemoryController
    // The pixel budget the call site wants at actual size. The window zoom grows it, and the cache
    // key carries the grown value, not this base.
    var maximumSize: CGFloat = 400
    var compact = false
    // A preview framed by the window, not by rem, is capped by the screen at every zoom, so its
    // budget already covers the largest size it can be drawn and growing it only wastes memory.
    var followsZoom = true
    @State private var image: NSImage?
    @State private var unavailable = false

    /// Decoded image pixels, not a layout length: the base budget grown by the window zoom.
    private var pixelBudget: CGFloat {
        followsZoom ? MuesliZoomWindowSizing.zoomedPixelBudget(maximumSize, factor: MuesliTheme.zoom.factor) : maximumSize
    }

    var body: some View {
        Group {
            if compact && (item.mediaDeletedAt != nil || unavailable) {
                Label(item.mediaDeletedAt != nil ? "Screenshot expired" : "Preview unavailable", systemImage: "photo")
                    .font(MuesliTheme.caption()).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            else if item.mediaDeletedAt != nil {
                VStack(spacing: rem(12)) {
                    Label("Screenshot expired", systemImage: "text.page")
                    Text(item.text.isEmpty ? "App history is still available." : item.text)
                        .lineLimit(12).textSelection(.enabled)
                }.font(MuesliTheme.body()).padding(rem(20))
            }
            else if let image { Image(nsImage: image).resizable().scaledToFit() }
            else if unavailable { Label("Capture unavailable or incomplete", systemImage: "photo.badge.exclamationmark").font(MuesliTheme.font(.caption)).multilineTextAlignment(.center) }
            else { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
        }
        .task(id: item.id + item.path + String(describing: item.mediaDeletedAt) + ":\(pixelBudget)") {
            image = nil; unavailable = false
            guard let url = memory.mediaURL(item) else { unavailable = true; return }
            let key = MemoryPreviewCache.key(path: item.path, frameIndex: item.frameIndex, budget: pixelBudget)
            if let cached = MemoryPreviewCache.images.object(forKey: key) { image = cached; return }
            do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
            let index = item.frameIndex, size = pixelBudget
            let loaded = await Task.detached(priority: .utility) { () -> NSImage? in
                if let index {
                    let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                    generator.appliesPreferredTrackTransform = true
                    generator.maximumSize = CGSize(width: size, height: size)
                    generator.requestedTimeToleranceBefore = .zero; generator.requestedTimeToleranceAfter = .zero
                    guard let cg = try? generator.copyCGImage(at: CMTime(value: Int64(index), timescale: 1), actualTime: nil) else { return nil }
                    return NSImage(cgImage: cg, size: .zero)
                }
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                      let width = properties[kCGImagePropertyPixelWidth] as? Int,
                      let height = properties[kCGImagePropertyPixelHeight] as? Int,
                      width >= 100, height >= 100,
                      let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: size
                      ] as CFDictionary) else { return nil }
                return NSImage(cgImage: cg, size: .zero)
            }.value
            guard !Task.isCancelled else { return }
            image = loaded; unavailable = loaded == nil
            if let loaded {
                MemoryPreviewCache.images.setObject(loaded, forKey: key, cost: Int(pixelBudget * pixelBudget * 4))
            }
        }
    }
}

// MARK: - 5. TIME TURNER CONTROLS
struct TimeTurnerControls: View {
    let controller: MuesliController
    let appState: AppState
    @Binding var isExpanded: Bool
    var standalone = false
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
    @State private var showsSettings = false
    @State private var showsSetup = false
    @State private var setupInitialStep = TimeTurnerSetupStep.introduction
    private var memory: VisualMemoryController { controller.visualMemory }
    /// The sheet grows with the zoom as a window does, but stays inside the window that presents
    /// it, falling back to the screen when there is none. The base is in unzoomed points and is the
    /// size at actual size.
    private var settingsSheetSize: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: 680, height: 650),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: NSScreen.main?.visibleFrame.size,
                                                presenting: presentingContentSize)
    }
    var body: some View {
        HStack {
            if !standalone {
            Button { isExpanded.toggle() } label: {
                HStack(spacing: rem(8)) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(MuesliTheme.textStyle(.caption).weight(.semibold)).frame(width: rem(12))
                    Label { Text("Time Turner") } icon: { Image(nsImage: TimeTurnerIcon.image(scale: MuesliTheme.zoom.factor)) }.font(MuesliTheme.font(.headline))
                }.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Collapse Time Turner" : "Expand Time Turner")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            }
            if memory.ambientMissingPermission != nil {
                Button("Review access…") { setupInitialStep = .permissions; showsSetup = true }
            }
            Text(memory.ambientStatus)
                .font(MuesliTheme.font(.caption)).foregroundStyle(.secondary).lineLimit(1)
                .help(memory.ambientStatus == "Skipping this app" ? "The current app is excluded from screen capture. Capture resumes when you switch to an allowed app." : memory.ambientStatus)
            if !standalone { Spacer() }
            if appState.config.timeTurnerEnabled {
                RecordingPauseButton(isPaused: memory.ambientPaused) { memory.toggleAmbientPause() }
                    .help(memory.ambientPaused ? "Resume screen history" : "Pause screen history")
            }
            if !appState.config.timeTurnerEnabled {
                Button("Set up Time Turner") { setupInitialStep = .introduction; showsSetup = true }
            }
            Button { showsSettings = true } label: {
                if standalone { Image(systemName: "gearshape") }
                else { Text("Settings…") }
            }.accessibilityLabel("Time Turner settings").help("Time Turner settings")
        }
        .task {
            memory.configureAmbient(appState.config, audioFallbackActive: appState.isMeetingRecording && !appState.config.useCoreAudioTap)
        }
        .padding(standalone ? 0 : rem(12))
        .background(standalone ? Color.clear : MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(10)))
        .sheet(isPresented: $showsSettings) {
            VStack(spacing: 0) {
                HStack {
                    Text("Time Turner").font(MuesliTheme.font(.title2))
                    Spacer()
                    Button("Open in Settings") {
                        showsSettings = false
                        appState.selectedSettingsPane = .experimental
                        controller.openSettingsTab()
                    }
                    Button("Done") { showsSettings = false }.keyboardShortcut(.cancelAction)
                }.padding(rem(20))
                ScrollView { TimeTurnerSettingsView(controller: controller, appState: appState).padding(rem(20)) }
            }.frame(width: settingsSheetSize.width, height: settingsSheetSize.height)
        }
        .sheet(isPresented: $showsSetup) {
            TimeTurnerSetupView(controller: controller, appState: appState, initialStep: setupInitialStep)
        }
        .onAppear { consumePermissionSetupRequest() }
        .onChange(of: appState.requestsTimeTurnerPermissionSetup) { _, _ in consumePermissionSetupRequest() }
    }

    private func consumePermissionSetupRequest() {
        guard standalone, appState.requestsTimeTurnerPermissionSetup else { return }
        appState.requestsTimeTurnerPermissionSetup = false
        setupInitialStep = .permissions
        showsSettings = false
        showsSetup = true
    }
}

// MARK: - 6. MEMORY SCRUB SURFACE
/// A native mouse tracking surface keeps scrubbing independent of the page's
/// vertical scroll gestures. Coordinates always use the whole track's bounds.
private struct MemoryScrubSurface: NSViewRepresentable {
    var onScrub: (Double) -> Void
    func makeNSView(context: Context) -> ScrubView { ScrubView() }
    func updateNSView(_ view: ScrubView, context: Context) { view.onScrub = onScrub }
    final class ScrubView: NSView {
        var onScrub: ((Double) -> Void)?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { scrub(event) }
        override func mouseDragged(with event: NSEvent) { scrub(event) }
        override func mouseUp(with event: NSEvent) { scrub(event) }
        private func scrub(_ event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            onScrub?(Double(min(1, max(0, point.x / max(1, bounds.width)))))
        }
    }
}

// MARK: - 7. MEMORY EXPLORER VIEW
struct MemoryExplorerView: View {
    let externalDay: Binding<Date>?
    let memory: VisualMemoryController
    @Environment(\.dismiss) private var dismiss
    @State private var daySnapshot = TimeTurnerDaySnapshot()
    @State private var day: Date
    @State private var playhead: Date
    @State private var selectedCaptureID: String?
    @State private var showsSearch = false
    let inline: Bool
    let onNavigate: ((Date, Date) -> Void)?
    let focusedSize: TimeTurnerFocusSize?
    let onClose: (() -> Void)?
    private var focusPresenter: TimeTurnerFocusPresenter { .shared }
    @State private var lastHapticTime = Date.distantPast
    init(initialMoment: VisualMemoryItem?, memory: VisualMemoryController, inline: Bool = false, externalDay: Binding<Date>? = nil, focusedSize: TimeTurnerFocusSize? = nil, onClose: (() -> Void)? = nil, onNavigate: ((Date, Date) -> Void)? = nil) {
        self.memory = memory
        self.externalDay = externalDay
        self.inline = inline
        self.focusedSize = focusedSize
        self.onClose = onClose
        self.onNavigate = onNavigate
        let selectedDay = externalDay?.wrappedValue ?? initialMoment?.capturedAt ?? Date()
        let initial = initialMoment.flatMap { Calendar.current.isDate($0.capturedAt, inSameDayAs: selectedDay) ? $0 : nil }
        _day = State(initialValue: selectedDay)
        _playhead = State(initialValue: initial?.capturedAt ?? selectedDay)
        _selectedCaptureID = State(initialValue: initial?.id)
    }
    @State private var confirmForget = false
    @State private var showsText = false
    private func expandExplorer() {
        guard inline, let selected else { return }
        focusPresenter.present(owner: NSApp.keyWindow, moment: selected, memory: memory) { date, time in
            day = date
            selectedCaptureID = nil
            playhead = time
        }
    }
    private func closeExplorer() { if let onClose { onClose() } else { dismiss() } }
    private var ordered: [VisualMemoryItem] { daySnapshot.moments }
    private var index: Int {
        if let selectedCaptureID, let exact = ordered.firstIndex(where: { $0.id == selectedCaptureID }) { return exact }
        return VisualMemoryDayTimeline.nearestIndex(in: ordered, to: playhead) ?? 0
    }
    private var dayInterval: DateInterval { Calendar.current.dateInterval(of: .day, for: day)! }
    private var scrubInterval: DateInterval { VisualMemoryDayTimeline.captureInterval(in: ordered) ?? DateInterval(start: dayInterval.start, duration: 1) }
    @State private var scrubScale = VisualMemoryScrubScale(dates: [])
    private var appNames: [String] { Array(Set(ordered.map(\.bundleID))).sorted() }
    private func select(_ offset: Int) { guard ordered.indices.contains(offset) else { return }; selectedCaptureID = ordered[offset].id; playhead = ordered[offset].capturedAt }
    private var earliestDay: Date { Calendar.current.startOfDay(for: min(memory.captureReadyAt ?? Date(), Date())) }
    private func moveDay(_ amount: Int) {
        if let next = Calendar.current.date(byAdding: .day, value: amount, to: day) { day = max(earliestDay, min(Date(), next)) }
    }
    private func appIcon(_ item: VisualMemoryItem, size: CGFloat = rem(22)) -> some View {
        TargetApplicationIconView(appName: item.source, bundleIdentifier: item.bundleID, size: size)
            .accessibilityLabel(item.source).help(item.source)
    }
    // Placeholder until the GeometryReader reports the measured width, which is already in real points.
    @State private var trackWidth: CGFloat = 800
    private struct AppMarker: Identifiable {
        let item: VisualMemoryItem
        let x: CGFloat
        let lane: Int
        var id: String { item.id }
    }
    // Keep a single icon row; all captures remain reachable through the scrubber.
    // The current app is always visible in the header, including dense sections.
    private func iconMarkers(width: CGFloat) -> [AppMarker] {
        let scale = scrubScale
        var markers: [AppMarker] = []
        var previousBundle: String?
        for item in ordered {
            defer { previousBundle = item.bundleID }
            guard item.bundleID != previousBundle else { continue }
            let x = min(max(rem(14), width - rem(14)), max(rem(14), scale.fraction(for: item.capturedAt) * width))
            guard markers.last.map({ x - $0.x >= rem(30) }) ?? true else { continue }
            markers.append(AppMarker(item: item, x: x, lane: 0))
        }
        return markers
    }
    private var trackHeight: CGFloat { rem(34) }
    private var selected: VisualMemoryItem? { ordered.indices.contains(index) ? ordered[index] : nil }
    private var dayScrubber: some View {
        let scale = scrubScale
        // Read here so Observation tracks the zoom; a read inside the Canvas closure alone is not tracked.
        let m = MuesliTheme.metrics
        return VStack(spacing: rem(8)) {
            HStack {
                Text(playhead.formatted(date: .omitted, time: .standard)).monospacedDigit()
                if let selected, abs(selected.capturedAt.timeIntervalSince(playhead)) > 120 {
                    Text("Gap · showing nearest capture at \(selected.capturedAt.formatted(date: .omitted, time: .standard))").foregroundStyle(.secondary)
                }
                if scale.compressesGaps { Text("Gaps compressed").foregroundStyle(.secondary).help("Long gaps use less space. Timestamps remain exact.") }
                Spacer()
                Button { select(max(0, index - 1)) } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0).accessibilityLabel("Previous moment").keyboardShortcut(.leftArrow, modifiers: [])
                Text("\(index + 1) / \(ordered.count)").monospacedDigit().foregroundStyle(.secondary)
                Button { select(min(ordered.count - 1, index + 1)) } label: { Image(systemName: "chevron.right") }
                    .disabled(index == ordered.count - 1).accessibilityLabel("Next moment").keyboardShortcut(.rightArrow, modifiers: [])
            }.font(MuesliTheme.font(.caption))
            GeometryReader { geometry in
                ZStack(alignment: .topLeading) {
                    Capsule().fill(.primary.opacity(0.07)).frame(height: rem(4)).offset(y: rem(14))
                    Canvas { context, size in
                        for (offset, item) in ordered.enumerated() {
                            let x = min(max(0, size.width - m.rem(2)), scale.fraction(for: item.capturedAt) * size.width)
                            let next = offset + 1 < ordered.count ? ordered[offset + 1].capturedAt : item.capturedAt.addingTimeInterval(1)
                            let duration = min(120, max(1, next.timeIntervalSince(item.capturedAt)))
                            let width = max(m.rem(2), (scale.fraction(for: item.capturedAt.addingTimeInterval(duration)) - scale.fraction(for: item.capturedAt)) * size.width)
                            context.fill(Path(roundedRect: CGRect(x: x, y: m.rem(14), width: min(width, size.width - x), height: m.rem(4)), cornerRadius: m.rem(3)), with: .color(.primary.opacity(0.25)))
                        }
                    }
                    ForEach(iconMarkers(width: geometry.size.width)) { marker in
                        appIcon(marker.item)
                            .padding(rem(3))
                            .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(7)))
                            .offset(x: marker.x - rem(14), y: CGFloat(marker.lane) * rem(30))
                            .allowsHitTesting(false)
                    }
                    RoundedRectangle(cornerRadius: rem(2)).fill(MuesliTheme.accentText).frame(width: rem(3), height: trackHeight)
                        .offset(x: max(0, min(geometry.size.width - rem(3), scale.fraction(for: playhead) * geometry.size.width)))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .onAppear { trackWidth = geometry.size.width }
                .onChange(of: geometry.size.width) { _, width in trackWidth = width }
                .contentShape(Rectangle())
                .overlay {
                    MemoryScrubSurface { fraction in
                        let nextTime = scale.date(at: fraction) ?? playhead
                        let nextIndex = VisualMemoryDayTimeline.nearestIndex(in: ordered, to: nextTime)
                        if let nextIndex, ordered[nextIndex].bundleID != selected?.bundleID,
                           Date().timeIntervalSince(lastHapticTime) > 0.08 {
                            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            lastHapticTime = Date()
                        }
                        selectedCaptureID = nil
                        playhead = nextTime
                    }
                }
                .accessibilityElement().accessibilityLabel("Scrub entire day across apps")
                .accessibilityValue(playhead.formatted(date: .omitted, time: .standard))
                .accessibilityAdjustableAction { direction in
                    if direction == .increment { select(min(ordered.count - 1, index + 1)) }
                    else if direction == .decrement { select(max(0, index - 1)) }
                }
            }.frame(height: trackHeight)
            HStack {
                ForEach(0..<5) { tick in
                    if tick > 0 { Spacer() }
                    Text((scale.date(at: Double(tick) / 4) ?? scrubInterval.start).formatted(date: .omitted, time: scrubInterval.duration < 300 ? .standard : .shortened))
                }
            }.font(.system(size: rem(10), design: .monospaced)).foregroundStyle(.secondary)
        }
    }
    var body: some View { explorerContent }
    private var explorerContent: some View {
        VStack(spacing: 0) {
            HStack(spacing: rem(12)) {
                if !inline {
                    Image(systemName: "clock.arrow.circlepath").foregroundStyle(MuesliTheme.accentText)
                    Text("Time Turner").font(MuesliTheme.font(size: 16, weight: .semibold))
                } else if let selected {
                    appIcon(selected, size: rem(20))
                    Text(selected.source.trimmingCharacters(in: CharacterSet(charactersIn: " ·")))
                        .font(MuesliTheme.font(.caption)).lineLimit(1).frame(maxWidth: rem(220), alignment: .leading)
                }
                Spacer()
                if externalDay == nil {
                HStack(spacing: rem(8)) {
                Button { moveDay(-1) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Previous day").disabled(Calendar.current.startOfDay(for: day) <= earliestDay)
                DatePicker("Day", selection: $day, in: earliestDay...Date(), displayedComponents: .date).labelsHidden().fixedSize()
                Button { moveDay(1) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Next day").disabled(Calendar.current.isDateInToday(day))
                }
                .padding(inline ? 0 : rem(6))
                .modifier(TimeTurnerControlSurface(enabled: !inline))
                }
                Spacer()
                Button { showsSearch.toggle() } label: { Image(systemName: "magnifyingglass") }
                    .accessibilityLabel("Search screen history")
                    .help("Search by text, app, and date")
                    .popover(isPresented: $showsSearch) {
                        TimeTurnerSearchView(memory: memory, initialDay: day) { item in
                            daySnapshot.prepare(for: item.capturedAt)
                            scrubScale = VisualMemoryScrubScale(dates: daySnapshot.moments.map(\.capturedAt))
                            day = item.capturedAt
                            selectedCaptureID = item.id
                            playhead = item.capturedAt
                            showsSearch = false
                        }
                    }
                Label("On this Mac", systemImage: "lock").font(MuesliTheme.font(.caption)).foregroundStyle(.secondary)
                if inline {
                    Button { expandExplorer() } label: { Image(systemName: "arrow.up.left.and.arrow.down.right").frame(width: rem(26), height: rem(26)) }
                        .buttonStyle(.plain).accessibilityLabel("Expand screen history").disabled(selected == nil)
                } else {
                    Button { closeExplorer() } label: { Image(systemName: "xmark").frame(width: rem(26), height: rem(26)) }
                        .modifier(TimeTurnerGlassButtons(enabled: true)).accessibilityLabel("Close screen history").keyboardShortcut(.cancelAction)
                }
            }.modifier(TimeTurnerGlassButtons(enabled: !inline))
                .padding(.horizontal, rem(24)).padding(.vertical, rem(16))
            if let selected {
                HStack(alignment: .top, spacing: 0) {
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: rem(14)).fill(.black.opacity(0.08))
                        // Sized for the largest window the screen allows, which zoom cannot exceed.
                        MemoryImageView(item: selected, memory: memory, maximumSize: inline ? 1800 : 3000,
                                        followsZoom: false)
                            .padding(rem(12)).frame(maxWidth: .infinity, maxHeight: .infinity)
                        if !inline {
                        HStack(spacing: rem(12)) {
                            Image(systemName: "macwindow")
                            VStack(alignment: .leading, spacing: rem(3)) {
                                Text(selected.source.trimmingCharacters(in: CharacterSet(charactersIn: " ·"))).lineLimit(1).font(MuesliTheme.font(size: 12, weight: .medium))
                                Text(selected.capturedAt.formatted(date: .abbreviated, time: .standard)).font(.system(size: rem(11), design: .monospaced)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: rem(8))
                            Button { if inline { expandExplorer() } else { showsText.toggle() } } label: { Image(systemName: "text.viewfinder").frame(width: rem(28), height: rem(28)) }
                                .help("Show captured text").accessibilityLabel("Show captured text")
                            Menu {
                                Button("Forget this chunk…", role: .destructive) { confirmForget = true }
                            } label: { MuesliTheme.menuLabelSymbol("ellipsis").frame(width: rem(20)) }.menuStyle(.borderlessButton).fixedSize()
                        }
                        .padding(rem(12)).modifier(TimeTurnerControlSurface(enabled: true))
                        .modifier(TimeTurnerGlassButtons(enabled: true))
                        .padding(rem(18))
                        }
                    }
                    .onTapGesture(count: 2) { if inline { expandExplorer() } }
                    if showsText {
                        VStack(alignment: .leading, spacing: rem(12)) {
                            HStack {
                                Text("Captured text").font(MuesliTheme.font(.headline))
                                Spacer()
                                Button { showsText = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain).accessibilityLabel("Hide captured text")
                            }
                            ScrollView { Text(selected.text.isEmpty ? "No readable text in this moment." : selected.text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                            if !selected.text.isEmpty {
                                Button("Copy text") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(selected.text, forType: .string) }
                            }
                        }.padding(rem(18)).frame(width: rem(260))
                    }
                }
                .padding(.horizontal, rem(20)).frame(maxWidth: .infinity, maxHeight: .infinity)
                dayScrubber
                    .buttonStyle(.plain)
                    .padding(.horizontal, rem(20)).padding(.vertical, rem(12))
            } else {
                TimeTurnerEmptyState(title: "No captures on this day", symbol: "calendar",
                                     detail: "Choose another day to browse your screen history.")
            }
        }
        .task(id: "\(day)|\(memory.catalogRevision)") {
            let requestedDay = day
            let moments = (try? await memory.moments(on: requestedDay)) ?? []
            guard !Task.isCancelled, requestedDay == day else { return }
            daySnapshot.load(moments, on: requestedDay)
            scrubScale = VisualMemoryScrubScale(dates: moments.map(\.capturedAt))
        }
        .onChange(of: externalDay?.wrappedValue) { _, value in
            if let value { day = value }
        }
        .onChange(of: day) { _, _ in
            externalDay?.wrappedValue = day
            daySnapshot.prepare(for: day)
            scrubScale = VisualMemoryScrubScale(dates: daySnapshot.moments.map(\.capturedAt))
            if !Calendar.current.isDate(playhead, inSameDayAs: day) {
                playhead = ordered.first?.capturedAt ?? dayInterval.start
            }
        }
        .onChange(of: playhead) { _, value in onNavigate?(day, value) }
        .frame(width: inline ? nil : (focusedSize?.value.width ?? rem(1000)), height: inline ? (ordered.isEmpty ? nil : rem(520)) : (focusedSize?.value.height ?? rem(760)))
        .frame(minHeight: inline && ordered.isEmpty ? rem(220) : nil)
        .modifier(TimeTurnerGlass(cornerRadius: inline ? rem(18) : rem(24)))
        .confirmationDialog("Forget this recording chunk?", isPresented: $confirmForget) {
            Button("Delete chunk, history and recaps", role: .destructive) { if let selected { memory.delete(selected) }; closeExplorer() }
        } message: { Text("All moments sharing this archive chunk, their captured text and associated recaps will be deleted together.") }
    }
}

// MARK: - 8. TIME TURNER SEARCH VIEW
/// Transient search filters share the CLI's read-only SQLite retrieval contract.
private struct TimeTurnerSearchView: View {
    let memory: VisualMemoryController
    let initialDay: Date
    let onSelect: (VisualMemoryItem) -> Void
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
    @State private var query = ""
    @State private var app = ""
    @State private var restrictDate = false
    @State private var date = Date()
    @State private var results: [VisualMemoryItem] = []
    @State private var cursor: VisualMemoryCursor?
    @State private var loading = false
    @State private var error: String?
    @State private var page = 0
    @State private var generation = UUID()

    private var apps: [VisualMemoryController.HistoryApp] { memory.historyApps }
    private var request: String { "\(query)|\(app)|\(restrictDate)|\(restrictDate ? date.timeIntervalSince1970 : 0)" }
    /// The popover grows with the zoom as a window does, but stays inside the window that presents
    /// it, falling back to the screen when there is none. The base is in unzoomed points and is the
    /// size at actual size.
    private var popoverSize: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: 580, height: 460),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: NSScreen.main?.visibleFrame.size,
                                                presenting: presentingContentSize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: rem(12)) {
            Text("Search screen history").font(MuesliTheme.font(.headline))
            TextField("Search captured text or window titles", text: $query)
                .textFieldStyle(.roundedBorder).accessibilityLabel("Search captured text")
            HStack {
                Picker("App", selection: $app) {
                    Text("All apps").tag("")
                    ForEach(apps, id: \.id) { entry in Text(entry.name).tag(entry.id) }
                }.frame(maxWidth: rem(260))
                Toggle("On date", isOn: $restrictDate).toggleStyle(.checkbox)
                if restrictDate {
                    DatePicker("Capture date", selection: $date, in: ...Date(), displayedComponents: .date)
                        .labelsHidden().accessibilityLabel("Capture date")
                }
            }
            Divider()
            if let error {
                Text(error).foregroundStyle(.secondary)
                Button("Retry") { page += 1 }
            }
            if results.isEmpty && cursor == nil && !loading && error == nil {
                TimeTurnerEmptyState(title: "No matching captures", symbol: "magnifyingglass",
                                     detail: "Try different words, another app, or a wider date range.")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: rem(8)) {
                        ForEach(results) { item in
                            Button { onSelect(item) } label: {
                                HStack(spacing: rem(12)) {
                                    // A pixel budget at actual size, so the thumbnail stays sharp as
                                    // the window grows.
                                    MemoryImageView(item: item, memory: memory, maximumSize: 200)
                                        .frame(width: rem(100), height: rem(64)).clipped()
                                    VStack(alignment: .leading, spacing: rem(4)) {
                                        Text(item.source).font(MuesliTheme.font(.callout).weight(.medium)).lineLimit(1)
                                        Text(item.capturedAt.formatted(date: .abbreviated, time: .standard))
                                            .font(MuesliTheme.font(.caption)).foregroundStyle(.secondary)
                                        Text(item.text).font(MuesliTheme.font(.caption)).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "arrow.up.right")
                                }.padding(rem(8)).frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            .accessibilityLabel("Open \(item.source), \(item.capturedAt.formatted())")
                        }
                        if cursor != nil && !loading {
                            Button("Load more") { page += 1 }.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            if loading { ProgressView().controlSize(MuesliTheme.controlSize(.small)).frame(maxWidth: .infinity) }
            Text("Matches captured words and phrases · newest first")
                .font(MuesliTheme.font(.caption)).foregroundStyle(.secondary)
        }
        .padding(rem(18)).frame(width: popoverSize.width, height: popoverSize.height)
        .onAppear { date = initialDay }
        .task(id: request) {
            generation = UUID()
            results = []; cursor = nil
            await search(append: false)
        }
        .task(id: memory.catalogRevision) {
            await revalidateLoadedResults()
        }
        .task(id: page) {
            guard page > 0 else { return }
            await search(append: cursor != nil)
        }
    }

    /// Refresh only already loaded identities; new captures must not reset pagination.
    @MainActor private func revalidateLoadedResults() async {
        guard let store = memory.store, !results.isEmpty else { return }
        let token = generation
        let ids = results.map(\.id)
        let revision = memory.catalogRevision
        do {
            let current = try await Task.detached(priority: .utility) {
                try ids.compactMap { try store.moment(id: $0) }
            }.value
            guard !Task.isCancelled, token == generation else { return }
            guard revision == memory.catalogRevision else { return }
            // Preserve pages appended while this snapshot was being read.
            let refreshed = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
            let checked = Set(ids)
            results = results.compactMap { checked.contains($0.id) ? refreshed[$0.id] : $0 }
        } catch { /* A transient read error must not discard loaded pages. */ }
    }

    @MainActor private func search(append: Bool) async {
        let token = generation
        loading = true; error = nil
        do {
            if !append { try await Task.sleep(for: .milliseconds(250)) }
            guard let root = memory.store?.root else {
                throw NSError(domain: "TimeTurner", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Screen history is unavailable."])
            }
            let text = query, bundle = app.isEmpty ? nil : app
            let interval = restrictDate ? Calendar.current.dateInterval(of: .day, for: date) : nil
            let after = append ? cursor : nil
            let rows = try await Task.detached(priority: .userInitiated) {
                let store = try VisualMemoryStore(root: root, readOnly: true)
                return try store.searchMoments(text: text, from: interval?.start ?? .distantPast,
                    until: interval?.end ?? .distantFuture, app: bundle, limit: 51, after: after)
            }.value
            guard !Task.isCancelled, token == generation else { return }
            let batch = Array(rows.prefix(50))
            if append { results += batch } else { results = batch }
            await revalidateLoadedResults()
            guard !Task.isCancelled, token == generation else { return }
            cursor = rows.count > 50 ? batch.last.map {
                VisualMemoryCursor(capturedAtUnix: $0.capturedAt.timeIntervalSince1970, id: $0.id)
            } : nil
            loading = false
        } catch {
            guard !Task.isCancelled, token == generation else { return }
            self.error = error.localizedDescription
            loading = false
        }
    }
}

// MARK: - 9. TIME TURNER GLASS
private struct TimeTurnerGlass: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
}

// MARK: - 10. TIME TURNER GLASS BUTTONS
/// Native control glass, with legible fallbacks for older systems and accessibility.
private struct TimeTurnerGlassButtons: ViewModifier {
    let enabled: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func body(content: Content) -> some View {
        if enabled, !reduceTransparency, #available(macOS 26.0, *) {
            content.buttonStyle(.glass).buttonBorderShape(.capsule)
        } else if enabled {
            content.buttonStyle(.bordered)
        } else {
            content
        }
    }
}

// MARK: - 11. TIME TURNER CONTROL SURFACE
private struct TimeTurnerControlSurface: ViewModifier {
    let enabled: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func body(content: Content) -> some View {
        if !enabled { content }
        else if reduceTransparency {
            content.background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(14)))
        } else if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: rem(12)) {
                content.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: rem(14)))
            }
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: rem(14)))
        }
    }
}
