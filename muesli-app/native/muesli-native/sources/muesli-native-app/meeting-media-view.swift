// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Media View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import AVKit
import MuesliCore

struct MeetingMediaView: View {
    let meeting: MeetingRecord
    let controller: MuesliController
    let appState: AppState
    var showsStartControl = true
    /// The transport that the transcript beside this view drives, so both play the same
    /// recording from the same position.
    var playback: MeetingPlaybackModel? = nil
    @State private var mode = "Screen"
    @State private var selectedID: String?
    @State private var player: AVPlayer?
    @State private var loadError: String?

    private var memory: VisualMemoryController { controller.visualMemory }
    private var clips: [VisualMemoryItem] {
        memory.items.filter { $0.meetingID == meeting.id && $0.kind == .meetingVideo }.sorted { $0.capturedAt < $1.capturedAt }
    }
    private var hasSeparateAudio: Bool {
        meeting.savedRecordingPath.map { FileManager.default.fileExists(atPath: $0) } ?? false
    }
    private var selected: VisualMemoryItem? { clips.first { $0.id == selectedID } ?? clips.first }
    private var isActive: Bool { controller.activeLiveMeetingRecord()?.id == meeting.id }

    var body: some View {
        VStack(alignment: .leading, spacing: rem(12)) {
            if isActive {
                HStack {
                    if memory.recordingMeetingID == meeting.id {
                        Label(memory.pauseState.isPaused ? "Screen paused" : "Recording screen", systemImage: "record.circle")
                            .foregroundStyle(memory.pauseState.isPaused ? Color.secondary : MuesliTheme.destructiveText)
                        Text(memory.sourceName).lineLimit(1).foregroundStyle(MuesliTheme.textSecondary)
                        Spacer()
                        Button(memory.pauseState.userPaused ? "Resume screen" : "Pause screen") { controller.toggleMeetingScreenPause() }
                            .disabled(memory.isFinalizing || memory.isPreparing || appState.isMeetingRecordingPaused)
                        Button("Stop screen") { controller.stopMeetingScreenRecording() }.disabled(memory.isFinalizing)
                    } else if showsStartControl {
                        Button { controller.startMeetingScreenRecording() } label: { Label("Record Screen…", systemImage: "record.circle") }
                            .disabled(memory.isPreparing || memory.isFinalizing || appState.isMeetingRecordingPaused)
                        Text("Screen capture starts only after confirmation").font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                    }
                }
            }
            if memory.isPreparing || memory.isFinalizing {
                HStack { ProgressView().controlSize(MuesliTheme.controlSize(.small)); Text(memory.isFinalizing ? "Saving screen recording…" : memory.isAwaitingConfirmation ? "Choose a screen to record…" : "Preparing screen recording…") }
            }
            if memory.messageMeetingID == meeting.id, memory.recordingNeedsScreenPermission {
                Button("Review permissions", action: controller.showPermissionsSettings)
            }
            if memory.messageMeetingID == meeting.id, let message = memory.message {
                HStack { Text(message).font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.warningText); Spacer(); Button("Dismiss") { memory.message = nil } }
            }
            if !clips.isEmpty && hasSeparateAudio {
                // Tinted and compact: a media view option among small system buttons.
                HStack(spacing: MuesliTheme.spacing8) {
                    Text("Media").accessibilityHidden(true)
                    MuesliSegmentedSwitch(
                        options: ["Screen", "Audio"],
                        selection: $mode,
                        accessibilityLabel: "Media",
                        selectedKind: .tinted,
                        size: .compact,
                        title: { $0 == "Screen" ? "Video" : "Audio" }
                    )
                }
            }
            if mode == "Screen" || !hasSeparateAudio, let selected {
                if clips.count > 1 {
                    Picker("Recording", selection: Binding(get: { selected.id }, set: { selectedID = $0 })) {
                        ForEach(Array(clips.enumerated()), id: \.element.id) { index, clip in
                            Text("Part \(index + 1) · \(clip.capturedAt.formatted(date: .omitted, time: .shortened))").tag(clip.id)
                        }
                    }
                    .labelsHidden()
                    .accessibilityLabel("Recording")
                }
                if let player { MeetingVideoPlayerView(player: player).frame(minHeight: rem(220), idealHeight: rem(330), maxHeight: rem(400)) }
                if let loadError { Text(loadError).foregroundStyle(MuesliTheme.textSecondary) }
            } else if let path = meeting.savedRecordingPath, FileManager.default.fileExists(atPath: path) {
                MeetingRecordingPlayerView(recordingPath: path, playback: playback)
            }
        }
        .task(id: "\(mode)-\(hasSeparateAudio)-\(selected?.id ?? "none")") {
            player?.pause(); player = nil; loadError = nil
            guard mode == "Screen" || !hasSeparateAudio, let item = selected, let url = memory.mediaURL(item) else { return }
            guard FileManager.default.fileExists(atPath: url.path) else { loadError = "Screen recording unavailable"; return }
            player = AVPlayer(url: url)
        }
        .onDisappear { player?.pause(); player = nil }
        .onChange(of: clips.count) { _, count in if count > 0 && meeting.savedRecordingPath == nil { mode = "Screen" } }
    }
}

/// Avoid the system _AVKit_SwiftUI VideoPlayer metadata crash on macOS 26.6.2.
/// AppKit owns the transport controls while SwiftUI only hosts the native view.
struct MeetingVideoPlayerView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.showsFullScreenToggleButton = true
        view.videoGravity = .resizeAspect
        view.player = player
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        if view.player !== player { view.player = player }
    }

    static func dismantleNSView(_ view: AVPlayerView, coordinator: ()) {
        view.player?.pause()
        view.player = nil
    }
}
