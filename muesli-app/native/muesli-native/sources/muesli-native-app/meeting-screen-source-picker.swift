// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Screen Source Picker
// ───────────────────────────────────────────────────────────────
import AppKit
import SwiftUI
import ScreenCaptureKit

@MainActor
struct MeetingScreenSource: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let filter: SCContentFilter
    let isDisplay: Bool
    let icon: NSImage?
}

@MainActor
struct MeetingScreenSourcePicker: View {
    let sources: [MeetingScreenSource]
    let complete: (MeetingScreenSource?, Bool) -> Void
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
    @State private var selectedID: String?
    @State private var displays = false
    @State private var announce = false

    private var visibleSources: [MeetingScreenSource] { sources.filter { $0.isDisplay == displays } }

    var body: some View {
        VStack(alignment: .leading, spacing: rem(16)) {
            Text("Choose what to record").font(MuesliTheme.font(.title2).bold())
            Text("Screen and meeting audio are saved on this Mac.").foregroundStyle(MuesliTheme.textSecondary)
            // Tinted and compact: a list filter in a sheet whose Record Screen button is primary.
            HStack(spacing: MuesliTheme.spacing8) {
                Text("Source").accessibilityHidden(true)
                MuesliSegmentedSwitch(
                    options: [false, true],
                    selection: $displays,
                    accessibilityLabel: "Source",
                    selectedKind: .tinted,
                    size: .compact,
                    title: { $0 ? "Entire displays" : "Windows" }
                )
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: rem(200)), spacing: rem(12))], spacing: rem(12)) {
                    ForEach(visibleSources) { source in
                        Button { selectedID = source.id } label: {
                            VStack(alignment: .leading, spacing: rem(8)) {
                                MeetingScreenThumbnail(source: source)
                                    .frame(height: rem(120)).frame(maxWidth: .infinity)
                                    .background(.black.opacity(MuesliTheme.opacityLight))
                                    .clipShape(RoundedRectangle(cornerRadius: rem(8)))
                                HStack(spacing: rem(6)) {
                                    if let icon = source.icon { Image(nsImage: icon).resizable().frame(width: rem(18), height: rem(18)) }
                                    Text(source.title).font(MuesliTheme.font(.headline)).lineLimit(1)
                                }
                                Text(source.subtitle).font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary).lineLimit(1)
                            }
                            .padding(rem(8))
                            .background(selectedID == source.id ? MuesliTheme.accentSubtle : MuesliTheme.surfacePrimary)
                            .clipShape(RoundedRectangle(cornerRadius: rem(12)))
                            .overlay(RoundedRectangle(cornerRadius: rem(12)).strokeBorder(selectedID == source.id ? MuesliTheme.accentText : MuesliTheme.surfaceBorder, lineWidth: selectedID == source.id ? rem(2) : 1))
                        }.buttonStyle(.plain)
                        .accessibilityLabel("\(source.title), \(source.subtitle)")
                        .accessibilityAddTraits(selectedID == source.id ? .isSelected : [])
                    }
                }.padding(rem(2))
                if visibleSources.isEmpty { Text("No available windows. Choose an entire display instead.").foregroundStyle(MuesliTheme.textSecondary).padding() }
            }
            Divider()
            Toggle("Play ‘This meeting is being recorded’", isOn: $announce)
            Text("Let participants know before recording. Playback on this Mac may not reach remote participants.")
                .font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
            HStack {
                Button("Cancel") { complete(nil, false) }.keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    complete(sources.first { $0.id == selectedID }, announce)
                } label: {
                    Text("Record Screen")
                        .font(MuesliTheme.font(size: 12, weight: .semibold))
                        .padding(.horizontal, MuesliTheme.spacing12)
                        .frame(minHeight: rem(28))
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selectedID == nil)
                .buttonStyle(.muesli(.primary))
            }
        }
        .padding(rem(24)).frame(width: sheetSize.width, height: sheetSize.height)
        .font(MuesliTheme.body())
        .onChange(of: displays) { _, _ in selectedID = nil }
    }

    /// The zoomed sheet, capped to the window that presents it and to the screen. The base is the
    /// size at actual size and below, so those steps lay out exactly as before.
    private var sheetSize: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(
            base: CGSize(width: 700, height: 540), factor: MuesliTheme.zoom.factor,
            screen: NSScreen.main?.visibleFrame.size, presenting: presentingContentSize
        )
    }
}

@MainActor
private struct MeetingScreenThumbnail: View {
    let source: MeetingScreenSource
    @State private var image: NSImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image { Image(nsImage: image).resizable().scaledToFit() }
            else if failed { Label("Preview unavailable", systemImage: "rectangle.on.rectangle").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary) }
            else { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
        }
        .task(id: source.id) {
            let config = SCStreamConfiguration()
            let rect = source.filter.contentRect
            // Capture pixels for the thumbnail bitmap, not a layout length, so it stays fixed.
            config.width = 440
            config.height = max(2, Int(440 * rect.height / max(1, rect.width)))
            config.showsCursor = false
            config.scalesToFit = true
            config.ignoreShadowsSingleWindow = true
            do {
                let captured = try await SCScreenshotManager.captureImage(contentFilter: source.filter, configuration: config)
                guard !Task.isCancelled else { return }
                image = NSImage(cgImage: captured, size: .zero)
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}
