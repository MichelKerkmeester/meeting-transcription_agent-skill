// ───────────────────────────────────────────────────────────────
// MODULE: Sync Origin Display
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore

enum SyncOriginDisplay {
    static let iOSSource = "ios"
    static let iOSBadgeLabel = "iOS"
    static let iOSBadgeHelp = "Synced from muesli for iOS"

    static func badgeLabel(forDictationSource source: String) -> String? {
        source.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == iOSSource
            ? iOSBadgeLabel
            : nil
    }

    static func badgeLabel(forMeetingSource source: MeetingSource) -> String? {
        source == .granolaImport ? "Imported from Granola" : (source == .iOS ? iOSBadgeLabel : nil)
    }

    static func help(forMeetingSource source: MeetingSource) -> String {
        source == .granolaImport ? "Imported from a Granola CSV. Date is document creation time; duration and audio are unavailable." : iOSBadgeHelp
    }
}

extension RecordOriginFilter {
    var label: String {
        switch self {
        case .all: return "All"
        case .thisMac: return "This Mac"
        case .fromIPhone: return "From iPhone"
        }
    }
}

struct RecordOriginPicker: View {
    @Binding var selection: RecordOriginFilter

    var body: some View {
        // Tinted, not primary: this filter sits under a page's own primary action. The labels
        // already name the devices, so the segments carry no icons.
        MuesliSegmentedSwitch(
            selection: $selection,
            accessibilityLabel: "Record source",
            selectedKind: .tinted,
            title: \.label
        )
        .help("Filter by the device where the recording was created")
    }
}

struct SyncOriginBadge: View {
    let label: String
    var help: String = SyncOriginDisplay.iOSBadgeHelp

    var body: some View {
        Text(label)
            .font(.system(size: rem(10), weight: .bold, design: .monospaced))
            .foregroundStyle(MuesliTheme.accentText)
            .padding(.horizontal, rem(5))
            .padding(.vertical, rem(2))
            .background(MuesliTheme.accentSubtle)
            .clipShape(RoundedRectangle(cornerRadius: rem(4)))
            .help(help)
            .accessibilityLabel(help)
    }
}
