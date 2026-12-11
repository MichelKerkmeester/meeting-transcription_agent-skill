// ───────────────────────────────────────────────────────────────
// MODULE: Granola Import View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import UniformTypeIdentifiers
import MuesliCore

struct GranolaImportView: View {
    let controller: MuesliController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize
    @State private var showsExportGuide = true
    @State private var showsLargeGuide = false
    @State private var choosingFiles = false
    @State private var records: [GranolaImportRecord] = []
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var report: GranolaImportReport?

    var body: some View {
        VStack(alignment: .leading, spacing: rem(16)) {
            HStack {
                Text("Import from Granola").font(MuesliTheme.title2())
                Spacer()
                Button(report == nil ? "Cancel" : "Done") { dismiss() }.disabled(busy)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: rem(16)) {
                    if let report {
                        Label(report.imported > 0 ? "Your meetings have been imported." : "These meetings are already in muesli.", systemImage: "checkmark.circle")
                            .font(MuesliTheme.font(.headline))
                    } else {
                        if showsExportGuide {
                            Button { showsLargeGuide = true } label: {
                                GranolaExportGuideImage()
                                    .clipShape(RoundedRectangle(cornerRadius: rem(8)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Expand illustrated Granola export guide")
                        }
                        Button(records.isEmpty ? "Choose ZIP or CSV…" : "Choose different files…") { choosingFiles = true }
                            .disabled(busy)
                        if !records.isEmpty {
                            ForEach(Array(records.prefix(50).enumerated()), id: \.offset) { _, record in
                                VStack(alignment: .leading, spacing: rem(4)) {
                                    Text(record.title.isEmpty ? "Untitled document" : record.title).fontWeight(.medium)
                                    Text("Created \(record.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(record.workspace)")
                                        .font(MuesliTheme.font(.caption)).foregroundStyle(MuesliTheme.textSecondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Divider()
                            }
                            if records.count > 50 { Text("Previewing the first 50 meetings").font(MuesliTheme.font(.caption)) }
                        }
                    }
                    if let errorMessage { Text(errorMessage).foregroundStyle(MuesliTheme.destructiveText).textSelection(.enabled) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                if busy { ProgressView().controlSize(MuesliTheme.controlSize(.small)); Text("Processing export…") }
                Spacer()
                if report == nil && !records.isEmpty {
                    Button { importRecords() } label: {
                        Text("Import \(records.count) meetings")
                            .font(MuesliTheme.font(size: 12, weight: .semibold))
                            .padding(.horizontal, MuesliTheme.spacing12)
                            .frame(minHeight: rem(28))
                    }
                    .buttonStyle(.muesli(.primary))
                    .disabled(records.isEmpty || busy)
                }
            }
        }
        .padding(rem(24))
        .frame(width: sheetSize.width, height: sheetSize.height)
        .foregroundStyle(MuesliTheme.textPrimary)
        .background(MuesliTheme.backgroundBase)
        .interactiveDismissDisabled(busy)
        .sheet(isPresented: $showsLargeGuide) { GranolaExportGuideView() }
        .fileImporter(isPresented: $choosingFiles, allowedContentTypes: [.commaSeparatedText, .zip], allowsMultipleSelection: true) { result in
            switch result {
            case .failure(let error): errorMessage = error.localizedDescription
            case .success(let urls):
                busy = true; errorMessage = nil; records = []
                Task { @MainActor in
                    defer { busy = false }
                    do {
                        records = try await Task.detached(priority: .userInitiated) { try GranolaImport.read(files: urls) }.value
                        showsExportGuide = false
                    } catch { errorMessage = error.localizedDescription }
                }
            }
        }
    }

    /// The zoomed sheet, capped to the window that presents it and to the screen. The base is the
    /// size at actual size and below, so those steps lay out exactly as before.
    private var sheetSize: CGSize {
        MuesliZoomWindowSizing.sheetContentSize(
            base: CGSize(width: 620, height: report != nil ? 160 : (records.isEmpty ? 360 : 620)),
            factor: MuesliTheme.zoom.factor, screen: NSScreen.main?.visibleFrame.size,
            presenting: presentingContentSize
        )
    }

    private func importRecords() {
        busy = true; errorMessage = nil
        Task { @MainActor in
            defer { busy = false }
            do { report = try await controller.importGranolaMeetings(records) }
            catch { errorMessage = "Nothing was imported. \(error.localizedDescription)" }
        }
    }
}

struct GranolaExportGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.zoomPresentingContentSize) private var presentingContentSize

    /// The guide bitmap's own width, which the sheet lays out at actual size.
    private static let baseGuideWidth: CGFloat = 1048

    var body: some View {
        Group {
            if layout.scrolls {
                ScrollView([.horizontal, .vertical]) {
                    guide(width: layout.fullWidth)
                }
                .frame(width: layout.frameWidth)
                .frame(maxHeight: scrollHeightLimit)
            } else {
                guide(width: layout.frameWidth)
            }
        }
        .background(MuesliTheme.backgroundBase)
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .padding(rem(8))
                    .background(.regularMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close guide")
            .keyboardShortcut(.cancelAction)
            .padding(rem(8))
        }
    }

    /// The guide is a bitmap of fixed proportions, so it can only follow the zoom by growing. The
    /// sheet keeps the width the screen and the presenting window allow, and the guide scrolls
    /// inside it, which holds the picture at the same scale as the text around it instead of
    /// showing two scales in one sheet.
    static func guideLayout(
        factor: CGFloat, visible: CGSize?, presenting: CGSize? = nil
    ) -> (fullWidth: CGFloat, frameWidth: CGFloat, scrolls: Bool) {
        let fullWidth = baseGuideWidth * max(1, factor)
        let frameWidth = MuesliZoomWindowSizing.sheetContentSize(
            base: CGSize(width: baseGuideWidth, height: 0), factor: factor,
            screen: visible, presenting: presenting
        ).width
        return (fullWidth: fullWidth, frameWidth: frameWidth, scrolls: fullWidth > frameWidth)
    }

    private var layout: (fullWidth: CGFloat, frameWidth: CGFloat, scrolls: Bool) {
        Self.guideLayout(factor: MuesliTheme.zoom.factor, visible: NSScreen.main?.visibleFrame.size,
                         presenting: presentingContentSize)
    }

    /// Scrolling stops at the share of the screen the zoomed window sizing already caps at and at
    /// the presenting window, so the sheet stays inside both. A bound that is missing reads as no
    /// limit rather than a guessed height.
    private var scrollHeightLimit: CGFloat {
        let screen = (NSScreen.main?.visibleFrame.size.height).map { $0 * MuesliZoomWindowSizing.screenShare }
        return min(screen ?? .infinity, presentingContentSize?.height ?? .infinity)
    }

    private func guide(width: CGFloat) -> some View {
        GranolaExportGuideImage()
            .padding(rem(16))
            .frame(width: width)
    }
}

private struct GranolaExportGuideImage: View {
    private static let image: NSImage? = {
        guard let url = Bundle.module.url(forResource: "granola-export-guide", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        if let image = Self.image {
            Image(nsImage: image).resizable().scaledToFit()
                .accessibilityLabel("Illustrated guide: open Granola’s workspace menu, choose Settings, then Profile. Under Export historical data, choose Generate CSV, select your workspaces, and confirm.")
        } else {
            Text("In Granola: Settings → Profile → Export historical data → Generate CSV.")
                .foregroundStyle(MuesliTheme.textSecondary)
        }
    }
}
