// ───────────────────────────────────────────────────────────────
// MODULE: Local Storage Usage View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore

struct LocalStorageUsageView: View {
    @State private var usage: LocalStorageUsage?
    @State private var refreshID = UUID()
    @State private var isScanning = false
    @State private var showModels = false

    /// Category tags of the usage bar: the four rationed hues first, then three grays, so the
    /// bar stays mostly achromatic and no category borrows the look of a control.
    private let categories: [(LocalStorageUsage.Category, String, String, Color)] = [
        (.models, "Downloaded models", "cpu", MuesliTheme.info),
        (.meetingAudio, "Meeting audio", "waveform", MuesliTheme.success),
        (.meetingVideo, "Meeting video", "video", MuesliTheme.transcribing),
        (.feedbackCaptures, "Vidshot captures", "camera.viewfinder", MuesliTheme.recording),
        (.database, "Notes, transcripts & app database", "externaldrive", Color(hex: 0xE6E6E6)),
        (.waveformCache, "Audio waveform cache", "waveform.path", Color(hex: 0x9C9C9D)),
        (.other, "Other app data", "folder", Color(hex: 0x6A6B6C))
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: rem(16)) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: rem(4)) {
                    Text(usage.map { formatted($0.totalBytes) } ?? "Calculating…")
                        .font(MuesliTheme.font(size: 26, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text("muesli data and downloaded models").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                }
                Spacer()
                if isScanning { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
                Button { refreshID = UUID() } label: {
                    Image(systemName: "arrow.clockwise").frame(width: rem(28), height: rem(28))
                }
                    .buttonStyle(.muesli(.quiet)).disabled(isScanning).help("Refresh storage usage")
                    .accessibilityLabel("Refresh storage usage")
            }
            if let usage {
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        ForEach(categories, id: \.0) { category, _, _, color in
                            Rectangle().fill(color).frame(width: geometry.size.width * Double(usage.bytes[category, default: 0]) / Double(max(1, usage.totalBytes)))
                        }
                    }
                }
                .frame(height: rem(8)).background(.quaternary).clipShape(Capsule())
                .accessibilityHidden(true)

                ForEach(categories, id: \.0) { category, title, icon, color in
                    VStack(spacing: rem(12)) {
                        HStack(spacing: rem(12)) {
                            if category == .feedbackCaptures {
                                VidshotIcon().frame(width: rem(16), height: rem(16)).foregroundStyle(color).frame(width: rem(20))
                            } else {
                                Image(systemName: icon).foregroundStyle(color).frame(width: rem(20))
                            }
                            if category == .models && !usage.models.isEmpty {
                                Button { showModels.toggle() } label: {
                                    HStack(spacing: rem(6)) {
                                        Text(title)
                                        Image(systemName: showModels ? "chevron.down" : "chevron.right").font(MuesliTheme.textStyle(.caption2))
                                    }
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                .accessibilityValue(showModels ? "Expanded" : "Collapsed")
                            } else { Text(title) }
                            Spacer()
                            Text(formatted(usage.bytes[category, default: 0])).monospacedDigit().foregroundStyle(MuesliTheme.textSecondary)
                        }
                        if category == .models && showModels {
                            ForEach(usage.models) { model in
                                HStack {
                                    Text(model.name).lineLimit(1).help(model.name)
                                    Spacer()
                                    Text(formatted(model.bytes)).monospacedDigit()
                                }.font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary).padding(.leading, rem(30))
                            }
                        }
                    }
                }
                Divider()
                HStack {
                    Text("Includes shared model caches")
                        .help("Allocated file sizes in muesli’s app data and known model folders. Model caches may also be used by other muesli builds or apps. The database includes dictation history. APFS sharing and compression can affect physical disk usage. App binaries, temporary recordings and system-managed caches are excluded.")
                    Spacer()
                    if let free = usage.freeBytes { Text("\(formatted(free)) available") }
                }.font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                if usage.unavailableLocations > 0 {
                    Text("Some files could not be measured. Totals may be incomplete.").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                }
            }
        }
        .task(id: refreshID) {
            isScanning = true
            let support = AppIdentity.supportDirectoryURL
            let home = FileManager.default.homeDirectoryForCurrentUser
            let roots = [support.appendingPathComponent("Models"), home.appendingPathComponent(".cache/muesli/models"),
                         ManagedASRModelPlans.fluidAudioModelsRoot(),
                         home.appendingPathComponent("Documents/huggingface/models/argmaxinc/whisperkit-coreml")]
            let scan = Task.detached(priority: .utility) { LocalStorageUsage.scan(support: support, modelRoots: roots) }
            let snapshot = await withTaskCancellationHandler { await scan.value } onCancel: { scan.cancel() }
            guard !Task.isCancelled else { return }
            usage = snapshot
            isScanning = false
        }
    }

    private func formatted(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
