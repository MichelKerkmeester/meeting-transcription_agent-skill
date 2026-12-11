// ───────────────────────────────────────────────────────────────
// MODULE: Insights Share View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import MuesliCore
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 2. INSIGHTS SHARE SHEET
/// Adds the width bound only when there is one, so a sheet at actual size has no extra layout node.
private struct PreviewWidthCap: ViewModifier {
    let maxWidth: CGFloat?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let maxWidth { content.frame(maxWidth: maxWidth) } else { content }
    }
}

struct InsightsShareSheet: View {
    let snapshot: InsightsSnapshot
    let rangeLabel: String
    /// The screen area the sheet must fit, read when the parent builds the sheet.
    var visible: CGSize? = NSScreen.main?.visibleFrame.size

    @Environment(\.dismiss) private var dismiss
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
    @State private var image: NSImage?
    @State private var confirmation: String?
    @State private var saveErrorMessage: String?

    var body: some View {
        VStack(spacing: rem(20)) {
            HStack {
                VStack(alignment: .leading, spacing: rem(3)) {
                    Text("Share your activity")
                        .font(MuesliTheme.font(size: 20, weight: .semibold))
                        .tracking(rem(-0.4))
                    Text("A private snapshot with no transcripts or account details")
                        .font(MuesliTheme.font(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(1200 / 630, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: rem(12)))
                        .overlay(RoundedRectangle(cornerRadius: rem(12)).strokeBorder(.white.opacity(0.12)))
                        .shadow(color: .black.opacity(0.22), radius: rem(24), y: rem(12))
                } else {
                    RoundedRectangle(cornerRadius: rem(12))
                        .fill(.quaternary)
                        .aspectRatio(1200 / 630, contentMode: .fit)
                        .overlay { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
                }
            }
            // A zoomed preview is bounded so the buttons below it stay on a laptop screen.
            .modifier(PreviewWidthCap(maxWidth: Self.previewMaxWidth(factor: MuesliTheme.zoom.factor, visible: visible)))
            .accessibilityLabel("Preview of your muesli activity image")

            if let saveErrorMessage {
                HStack(alignment: .top, spacing: rem(10)) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(MuesliTheme.destructiveText)
                    VStack(alignment: .leading, spacing: rem(2)) {
                        Text("The image couldn’t be saved")
                            .font(MuesliTheme.font(size: 12, weight: .semibold))
                            .foregroundStyle(MuesliTheme.destructiveText)
                        Text(saveErrorMessage)
                            .font(MuesliTheme.caption())
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button {
                        self.saveErrorMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .frame(width: rem(28), height: rem(28))
                    }
                    .buttonStyle(.muesli(.quiet))
                    .accessibilityLabel("Dismiss save error")
                }
                .padding(rem(10))
                .background(MuesliTheme.recording.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: rem(9)))
                .overlay(RoundedRectangle(cornerRadius: rem(9)).strokeBorder(MuesliTheme.recording.opacity(0.18)))
            }

            HStack(spacing: rem(10)) {
                Button {
                    copyImage()
                } label: {
                    Label("Copy Image", systemImage: "doc.on.doc")
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button {
                    saveImage()
                } label: {
                    Label("Save PNG", systemImage: "arrow.down.to.line")
                }

                Button {
                    shareImage()
                } label: {
                    Label("Share…", systemImage: "square.and.arrow.up")
                        .font(MuesliTheme.font(size: 12, weight: .semibold))
                        .padding(.horizontal, MuesliTheme.spacing12)
                        .frame(minHeight: rem(28))
                }
                .buttonStyle(.muesli(.primary))

                Spacer()

                if let confirmation {
                    Label(confirmation, systemImage: "checkmark.circle.fill")
                        .font(MuesliTheme.font(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .disabled(image == nil)
        }
        .padding(rem(24))
        .frame(minWidth: sheetSize(760, 530).width, idealWidth: sheetSize(880, 530).width,
               minHeight: sheetSize(760, 530).height)
        .background(.regularMaterial)
        .task {
            image = InsightsShareRenderer.render(snapshot: snapshot, rangeLabel: rangeLabel)
        }
    }

    /// The sheet grows with the zoom as a window does, but stays inside the window that presents
    /// it, falling back to the screen when there is none. The base is in unzoomed points and is the
    /// size at actual size.
    /// The share card inside keeps its fixed size at every zoom.
    private func sheetSize(_ width: CGFloat, _ height: CGFloat) -> CGSize {
        MuesliZoomWindowSizing.sheetContentSize(base: CGSize(width: width, height: height),
                                                factor: MuesliTheme.zoom.factor,
                                                screen: visible,
                                                presenting: presentingContentSize)
    }

    /// The sheet's height follows the preview, which follows the sheet's width, so a clamped
    /// minimum alone cannot keep a zoomed sheet on the screen. Above actual size the preview is
    /// bounded to what is left of the screen share after the title row, the buttons, the gaps and
    /// the padding, which take about 160 points at actual size. Never narrower than the preview of
    /// an unzoomed sheet, and unbounded (nil) at actual size and below, where the sheet is as before.
    static func previewMaxWidth(factor: CGFloat, visible: CGSize?) -> CGFloat? {
        guard factor > 1, let visible else { return nil }
        let chrome: CGFloat = 160 * factor
        let room = visible.height * MuesliZoomWindowSizing.screenShare - chrome
        let unzoomedPreview: CGFloat = 880 - 48
        return max(room * (1200.0 / 630.0), unzoomedPreview)
    }

    private func copyImage() {
        guard let image else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
        showConfirmation("Copied")
    }

    private func saveImage() {
        guard let image, let png = InsightsShareRenderer.pngData(for: image) else { return }
        saveErrorMessage = nil
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "muesli activity – \(rangeLabel).png"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                let result = await Task.detached(priority: .utility) {
                    InsightsShareFileWriter.write(png, to: url)
                }.value
                switch result {
                case .saved:
                    saveErrorMessage = nil
                    showConfirmation("Saved")
                case .failed(let message):
                    saveErrorMessage = message
                }
            }
        }
    }

    private func shareImage() {
        guard let image else { return }
        InsightsNativeSharePicker.show(image: image)
    }

    private func showConfirmation(_ message: String) {
        withAnimation(.easeOut(duration: 0.16)) { confirmation = message }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard confirmation == message else { return }
            withAnimation(.easeOut(duration: 0.16)) { confirmation = nil }
        }
    }
}

// MARK: - 3. INSIGHTS SHARE SAVE RESULT
enum InsightsShareSaveResult: Equatable, Sendable {
    case saved
    case failed(String)
}

// MARK: - 4. INSIGHTS SHARE FILE WRITER
enum InsightsShareFileWriter {
    static func write(_ png: Data, to url: URL) -> InsightsShareSaveResult {
        do {
            try png.write(to: url, options: .atomic)
            return .saved
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

// MARK: - 5. INSIGHTS SHARE RENDERER
@MainActor
enum InsightsShareRenderer {
    // The exported PNG has one pixel size at every zoom step.
    static let size = CGSize(width: 1200, height: 630)

    static func render(snapshot: InsightsSnapshot, rangeLabel: String) -> NSImage? {
        AppFonts.registerForRenderingIfNeeded()
        let renderer = ImageRenderer(
            content: InsightsShareCard(snapshot: snapshot, rangeLabel: rangeLabel, showsNumbers: true)
                .frame(width: size.width, height: size.height)
        )
        renderer.scale = 1
        renderer.isOpaque = true
        return renderer.nsImage
    }

    static func renderTemplate() -> NSImage? {
        AppFonts.registerForRenderingIfNeeded()
        let emptyTotals = InsightsTotals(dictationWords: 0, dictationSessions: 0, meetingWords: 0, meetings: 0, averageWPM: 0)
        let snapshot = InsightsSnapshot(
            range: .twelveMonths,
            generatedAt: Date(),
            lifetime: emptyTotals,
            selected: emptyTotals,
            dailyActivity: [],
            currentStreakDays: 0,
            longestStreakDays: 0,
            activeDaysInRange: 0,
            dictationWords: [],
            meetingWords: []
        )
        let renderer = ImageRenderer(
            content: InsightsShareCard(snapshot: snapshot, rangeLabel: "YOUR RANGE", showsNumbers: false)
                .frame(width: size.width, height: size.height)
        )
        renderer.scale = 1
        renderer.isOpaque = true
        return renderer.nsImage
    }

    nonisolated static func pngData(for image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiff) else { return nil }
        return representation.representation(using: .png, properties: [.compressionFactor: 0.82])
    }
}

// MARK: - 6. INSIGHTS SHARE CARD
// Rendered into the exported PNG, so its lengths stay fixed points and its fonts read
// `MuesliTheme.fixed`: the image must not change with the window zoom.
private struct InsightsShareCard: View {
    let snapshot: InsightsSnapshot
    let rangeLabel: String
    let showsNumbers: Bool

    private let pale = Color(red: 0.91, green: 0.95, blue: 0.98)
    private let muted = Color(red: 0.61, green: 0.68, blue: 0.74)
    private let cyan = Color(red: 0.20, green: 0.78, blue: 0.91)

    var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.071, blue: 0.090)

            if let background = InsightsBrandAssets.shareBackground {
                Image(nsImage: background)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 1200, height: 630)
                    .clipped()
            }

            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.050, blue: 0.068).opacity(0.08),
                    Color(red: 0.045, green: 0.062, blue: 0.080).opacity(0.12),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text(rangeLabel.uppercased())
                        .font(MuesliTheme.fixed.font(size: 14, weight: .semibold))
                        .tracking(1.9)
                        .foregroundStyle(pale.opacity(0.82))
                    Spacer()
                    MuesliShareMark(color: pale)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color(red: 0.035, green: 0.050, blue: 0.068).opacity(0.44))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.12)))
                }

                Spacer(minLength: 34)

                Text(showsNumbers ? snapshot.selected.dictationWords.formatted() : "—")
                    .font(MuesliTheme.fixed.font(size: 108, weight: .bold, design: .rounded))
                    .tracking(-5)
                    .monospacedDigit()
                    .foregroundStyle(pale)
                Text("WORDS DICTATED")
                    .font(MuesliTheme.fixed.font(size: 18, weight: .bold))
                    .tracking(2.8)
                    .foregroundStyle(muted)

                Text(showsNumbers ? "\(snapshot.selected.meetingWords.formatted()) words transcribed in meetings" : "— words transcribed in meetings")
                    .font(MuesliTheme.fixed.font(size: 18, weight: .medium))
                    .foregroundStyle(muted)

                Spacer(minLength: 36)

                HStack(spacing: 0) {
                    shareDatum(value: showsNumbers ? snapshot.selected.meetings.formatted() : "—", label: "MEETINGS")
                    shareDivider
                    shareDatum(value: showsNumbers ? "\(Int(snapshot.selected.averageWPM.rounded()))" : "—", label: "DICTATION WPM")
                    shareDivider
                    shareDatum(value: showsNumbers ? dayCount(snapshot.currentStreakDays) : "—", label: "CURRENT STREAK")
                    shareDivider
                    shareDatum(value: showsNumbers ? dayCount(snapshot.longestStreakDays) : "—", label: "LONGEST STREAK")
                }
                .padding(.vertical, 24)
                .background(Color(red: 0.035, green: 0.050, blue: 0.068).opacity(0.48))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.16)))

                Spacer(minLength: 30)

                HStack {
                    Text("Private by design. Made on this Mac.")
                        .font(MuesliTheme.fixed.font(size: 15, weight: .medium))
                        .foregroundStyle(pale.opacity(0.88))
                        .shadow(color: Color.black.opacity(0.48), radius: 3, y: 1)
                    Spacer()
                    Text("muesli.works")
                        .font(MuesliTheme.fixed.font(size: 15, weight: .semibold))
                        .foregroundStyle(cyan)
                        .shadow(color: Color.black.opacity(0.48), radius: 3, y: 1)
                }
            }
            .padding(54)
        }
    }

    private func shareDatum(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(value)
                .font(MuesliTheme.fixed.font(size: 30, weight: .semibold, design: .rounded))
                .tracking(-0.8)
                .monospacedDigit()
                .foregroundStyle(pale)
            Text(label)
                .font(MuesliTheme.fixed.font(size: 12, weight: .bold))
                .tracking(1.7)
                .foregroundStyle(muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
    }

    private var shareDivider: some View {
        Rectangle().fill(Color.white.opacity(0.11)).frame(width: 1, height: 58)
    }

    private func dayCount(_ value: Int) -> String {
        "\(value) \(value == 1 ? "DAY" : "DAYS")"
    }
}

// MARK: - 7. MUESLI SHARE MARK
// Drawn only inside the exported share card, so it stays at fixed points like the card.
private struct MuesliShareMark: View {
    let color: Color

    var body: some View {
        HStack(spacing: 11) {
            if let icon = InsightsBrandAssets.appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Text("muesli")
                .font(MuesliTheme.fixed.font(size: 30, weight: .bold))
                .tracking(-1.1)
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("muesli")
    }
}

// MARK: - 8. INSIGHTS BRAND ASSETS
enum InsightsBrandAssets {
    static let shareBackground = image(
        bundledName: "insights-share-background",
        extension: "png",
        repositoryPath: "assets/insights-share-background.png"
    )
    static let appIcon = image(
        bundledName: "muesli_app_icon",
        extension: "png",
        repositoryPath: "assets/muesli_app_icon.png"
    )

    private static func image(bundledName: String, extension fileExtension: String, repositoryPath: String) -> NSImage? {
        if let bundledURL = Bundle.main.url(forResource: bundledName, withExtension: fileExtension),
           let image = NSImage(contentsOf: bundledURL) {
            return image
        }
        if let repositoryRoot = ProcessInfo.processInfo.environment["MUESLI_REPO_ROOT"],
           let image = NSImage(contentsOf: URL(fileURLWithPath: repositoryRoot, isDirectory: true).appendingPathComponent(repositoryPath)) {
            return image
        }
        let workingDirectoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        if let image = NSImage(contentsOf: workingDirectoryURL.appendingPathComponent(repositoryPath)) {
            return image
        }
        guard let runtime = try? RuntimePaths.resolve() else { return nil }
        return NSImage(contentsOf: runtime.repoRoot.appendingPathComponent(repositoryPath))
    }
}

// MARK: - 9. INSIGHTS NATIVE SHARE PICKER
@MainActor
private enum InsightsNativeSharePicker {
    private static var picker: NSSharingServicePicker?

    static func show(image: NSImage) {
        guard let sourceView = NSApp.keyWindow?.contentView else { return }
        let picker = NSSharingServicePicker(items: [image])
        self.picker = picker
        let anchor = NSRect(x: sourceView.bounds.midX, y: sourceView.bounds.midY, width: 1, height: 1)
        picker.show(relativeTo: anchor, of: sourceView, preferredEdge: .minY)
    }
}
