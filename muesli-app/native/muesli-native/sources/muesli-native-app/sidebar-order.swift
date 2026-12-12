// ───────────────────────────────────────────────────────────────
// MODULE: Sidebar Order
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 2. SIDEBAR ORDER
/// Local presentation only: stable IDs survive renamed labels and new destinations.
enum SidebarOrder {
    static let preferenceKey = "dashboard.sidebar.order.v1"
    /// The saved order. Chat keeps its place here so saved orders stay valid, and draws in the
    /// App section, which the saved order does not arrange.
    static let defaults: [DashboardTab] = [
        .timeline, .timeTurner, .dictations, .vidshots, .meetings, .people, .meetingChat, .dictionary
    ]

    static func tabs(from saved: String) -> [DashboardTab] {
        var seen = Set<String>()
        let known = saved.split(separator: ",").compactMap { DashboardTab(rawValue: String($0)) }
            .filter { defaults.contains($0) }
        return (known + defaults).filter { seen.insert($0.rawValue).inserted }
    }

    static func encode(_ tabs: [DashboardTab]) -> String {
        tabs.map(\.rawValue).joined(separator: ",")
    }

    static func moving(_ tab: DashboardTab, to target: DashboardTab, in saved: String) -> String {
        var order = tabs(from: saved)
        guard let source = order.firstIndex(of: tab), let destination = order.firstIndex(of: target),
              source != destination else { return saved }
        order.remove(at: source)
        order.insert(tab, at: destination)
        return encode(order)
    }

    static func inserting(_ tab: DashboardTab, relativeTo target: DashboardTab, after: Bool, in saved: String) -> String {
        guard defaults.contains(tab), defaults.contains(target), tab != target else { return saved }
        var order = tabs(from: saved)
        order.removeAll { $0 == tab }
        guard let index = order.firstIndex(of: target) else { return saved }
        order.insert(tab, at: index + (after ? 1 : 0))
        return encode(order)
    }

    /// The fixed rows of the App section, after Capture.
    static let footer: [DashboardTab] = [.meetingChat, .models, .shortcuts, .settings, .about]

    /// The saved destinations under their section headers, each section in the saved order.
    static func sections(from saved: String) -> [(section: SidebarSection, tabs: [DashboardTab])] {
        let order = tabs(from: saved)
        return SidebarSection.allCases.filter { $0 != .app }.map { section in
            (section, order.filter { SidebarSection.of($0) == section })
        }
    }

    /// Every saved destination in display order: section by section.
    static func displayOrder(from saved: String) -> [DashboardTab] {
        sections(from: saved).flatMap(\.tabs)
    }

    /// Whether a row takes a dragged destination: only one of its own section, so a drag never
    /// moves a row under another header. While the dragged one is unknown the drop is offered.
    static func acceptsDrop(of dragged: DashboardTab?, onto target: DashboardTab) -> Bool {
        guard let dragged else { return true }
        return SidebarSection.of(dragged) == SidebarSection.of(target)
    }

    /// The rows just above and below a destination within its section, for Move up and Move down.
    /// Moving to one of them with `moving` keeps the row inside its section.
    static func neighbors(of tab: DashboardTab, in saved: String) -> (above: DashboardTab?, below: DashboardTab?) {
        guard let rows = sections(from: saved).first(where: { $0.tabs.contains(tab) })?.tabs,
              let index = rows.firstIndex(of: tab) else { return (nil, nil) }
        return (index > 0 ? rows[index - 1] : nil, index + 1 < rows.count ? rows[index + 1] : nil)
    }
}

// MARK: - 2a. SIDEBAR SECTIONS
/// The numbers of the sidebar column: Raycast's 28 point rows.
enum SidebarMetrics {
    static let rowHeight: CGFloat = 28
}

/// The groups of the sidebar, each under a small gray header: what the library holds, what muesli
/// captures as it runs, and the app itself.
enum SidebarSection: String, CaseIterable {
    case library, capture, app

    var title: String {
        switch self {
        case .library: return "Library"
        case .capture: return "Capture"
        case .app: return "App"
        }
    }

    static func of(_ tab: DashboardTab) -> SidebarSection {
        switch tab {
        case .meetings, .people, .dictionary: return .library
        case .timeline, .timeTurner, .dictations, .vidshots, .insights: return .capture
        case .meetingChat, .models, .shortcuts, .settings, .about: return .app
        }
    }
}

// MARK: - 2b. SIDEBAR SHORTCUTS
/// The keys of the View menu that open each destination, which the sidebar shows as hints on
/// hover. Command-1 and Command-2 keep Dictations and Meetings; the rest follow the default order.
enum SidebarShortcuts {
    static let search = MuesliShortcut("f", .command)

    static let destinations: [(tab: DashboardTab, shortcut: MuesliShortcut)] = [
        (.dictations, MuesliShortcut("1", .command)),
        (.meetings, MuesliShortcut("2", .command)),
        (.timeline, MuesliShortcut("3", .command)),
        (.timeTurner, MuesliShortcut("4", .command)),
        (.vidshots, MuesliShortcut("5", .command)),
        (.people, MuesliShortcut("6", .command)),
        (.meetingChat, MuesliShortcut("7", .command)),
        (.dictionary, MuesliShortcut("8", .command)),
        (.models, MuesliShortcut("9", .command)),
    ]

    static func shortcut(for tab: DashboardTab) -> MuesliShortcut? {
        destinations.first { $0.tab == tab }?.shortcut
    }

    /// A row's tooltip: its name and, when it has one, its key.
    static func help(for tab: DashboardTab, label: String) -> String {
        guard let shortcut = shortcut(for: tab) else { return label }
        return "\(label) (\(shortcut.label))"
    }
}

/// What a destination row shows on its right, beside any New badge.
enum SidebarRowAccessory: Equatable {
    case none
    case count(Int)
    case shortcut(MuesliShortcut)

    /// The View menu key while the pointer is over the row, else the count of a row that has
    /// one: Dictations counts its dictations and Dictionary its words. Meetings and its folders
    /// keep their own counts.
    static func accessory(for tab: DashboardTab, isHovered: Bool, dictationCount: Int, dictionaryCount: Int = 0) -> SidebarRowAccessory {
        if isHovered, let shortcut = SidebarShortcuts.shortcut(for: tab) { return .shortcut(shortcut) }
        if tab == .dictations, dictationCount > 0 { return .count(dictationCount) }
        if tab == .dictionary, dictionaryCount > 0 { return .count(dictionaryCount) }
        return .none
    }
}

/// The destination a sidebar drag carries, read by the rows it passes so a row of another
/// section shows no drop marker.
@MainActor
enum SidebarDragSession {
    static var tab: DashboardTab?
}

// MARK: - 3. SIDEBAR TAB TYPE
private let sidebarTabType = UTType(exportedAs: "com.muesli.sidebar-tab", conformingTo: .data)

// MARK: - 4. SIDEBAR DRAG SOURCE MODIFIER
/// The drag gesture belongs to the label, inside Button's click recognizer.
/// Putting it around the Button lets native button tracking consume the mouse drag.
struct SidebarDragSourceModifier: ViewModifier {
    let tab: DashboardTab
    let label: String

    func body(content: Content) -> some View {
        if SidebarOrder.defaults.contains(tab), SidebarSection.of(tab) != .app {
            content
            .onDrag {
                SidebarDragSession.tab = tab
                let provider = NSItemProvider()
                provider.registerDataRepresentation(forTypeIdentifier: sidebarTabType.identifier, visibility: .ownProcess) { completion in
                    completion(Data(tab.rawValue.utf8), nil)
                    return nil
                }
                return provider
            } preview: {
                Text(label)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .padding(rem(8))
                    .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(8)))
            }
        } else {
            content
        }
    }
}

// MARK: - 5. SIDEBAR REORDER MODIFIER
/// Dedicated payload keeps navigation drags separate from folder and meeting drops.
struct SidebarReorderModifier: ViewModifier {
    let tab: DashboardTab
    let label: String
    @Binding var savedOrder: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var acceptsDrop = true

    /// Moves stay inside the row's section, so the neighbours are those of its section.
    private var neighbors: (above: DashboardTab?, below: DashboardTab?) {
        SidebarOrder.neighbors(of: tab, in: savedOrder)
    }

    func body(content: Content) -> some View {
        content
            .modifier(SidebarDropModifier(tab: tab, savedOrder: $savedOrder, enabled: acceptsDrop))
            .contextMenu {
                Button("Move up") { if let above = neighbors.above { move(tab, to: above) } }
                    .disabled(neighbors.above == nil)
                Button("Move down") { if let below = neighbors.below { move(tab, to: below) } }
                    .disabled(neighbors.below == nil)
                Divider()
                Button("Reset sidebar order") { savedOrder = "" }
            }
            .accessibilityHint("Drag to reorder within its section, or use the Move up and Move down actions.")
            .accessibilityAction(named: "Move up") {
                if let above = neighbors.above { move(tab, to: above) }
            }
            .accessibilityAction(named: "Move down") {
                if let below = neighbors.below { move(tab, to: below) }
            }
    }

    private func move(_ source: DashboardTab, to target: DashboardTab) {
        withAnimation(MuesliMotion.animation(MuesliMotion.navigation, reduceMotion: reduceMotion)) {
            savedOrder = SidebarOrder.moving(source, to: target, in: savedOrder)
        }
    }
}

// MARK: - 6. SIDEBAR DROP MODIFIER
struct SidebarDropModifier: ViewModifier {
    let tab: DashboardTab
    @Binding var savedOrder: String
    var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var insertionAfter: Bool?
    // Placeholder until the GeometryReader reports the measured row height, which already
    // carries the zoom; scaling this seed would change nothing a user can see.
    @State private var rowHeight: CGFloat = 36

    func body(content: Content) -> some View {
        if enabled {
            content
            .background {
                GeometryReader { geometry in
                    Color.clear
                        .onAppear { rowHeight = geometry.size.height }
                        .onChange(of: geometry.size.height) { _, height in rowHeight = height }
                }
            }
            .onDrop(of: [sidebarTabType], delegate: SidebarTabDropDelegate(
                target: tab, rowHeight: rowHeight, insertionAfter: $insertionAfter,
                commit: { source, after in
                    withAnimation(MuesliMotion.animation(MuesliMotion.navigation, reduceMotion: reduceMotion)) {
                        savedOrder = SidebarOrder.inserting(source, relativeTo: tab, after: after, in: savedOrder)
                    }
                }
            ))
            .overlay(alignment: insertionAfter == true ? .bottom : .top) {
                if insertionAfter != nil {
                    Capsule()
                        .fill(MuesliTheme.accentText)
                        .frame(height: rem(3))
                        .offset(y: insertionAfter == true ? rem(2) : rem(-2))
                        .allowsHitTesting(false)
                }
            }
            .onChange(of: savedOrder) { _, _ in insertionAfter = nil }
            .task(id: insertionAfter != nil) { @MainActor in
                // SwiftUI can omit dropExited as rows move, or deliver a final
                // dropUpdated after performDrop. Check physical release only
                // while a marker is visible; there is no idle polling.
                guard insertionAfter != nil else { return }
                while !Task.isCancelled {
                    if NSEvent.pressedMouseButtons & 1 == 0 {
                        insertionAfter = nil
                        return
                    }
                    do {
                        try await Task.sleep(for: .milliseconds(50))
                    } catch {
                        return
                    }
                }
            }
        } else {
            content
        }
    }
}

// MARK: - 7. SIDEBAR TAB DROP DELEGATE
private struct SidebarTabDropDelegate: DropDelegate {
    let target: DashboardTab
    let rowHeight: CGFloat
    @Binding var insertionAfter: Bool?
    let commit: (DashboardTab, Bool) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        guard info.hasItemsConforming(to: [sidebarTabType]) else { return false }
        let dragged = MainActor.assumeIsolated { SidebarDragSession.tab }
        return SidebarOrder.acceptsDrop(of: dragged, onto: target)
    }

    func dropEntered(info: DropInfo) {
        updateMarker(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        updateMarker(info: info)
        return DropProposal(operation: .move)
    }

    private func updateMarker(info: DropInfo) {
        // A late destination update must not resurrect the marker after release.
        insertionAfter = NSEvent.pressedMouseButtons & 1 != 0 && validateDrop(info: info)
            ? info.location.y >= rowHeight / 2 : nil
    }

    func dropExited(info: DropInfo) { insertionAfter = nil }

    func performDrop(info: DropInfo) -> Bool {
        let after = info.location.y >= rowHeight / 2
        insertionAfter = nil
        guard let provider = info.itemProviders(for: [sidebarTabType]).first else { return false }
        provider.loadDataRepresentation(forTypeIdentifier: sidebarTabType.identifier) { [target] data, _ in
            guard let data, let id = String(data: data, encoding: .utf8),
                  let source = DashboardTab(rawValue: id), SidebarOrder.defaults.contains(source),
                  SidebarOrder.acceptsDrop(of: source, onto: target) else { return }
            Task { @MainActor in commit(source, after) }
        }
        return true
    }
}

// MARK: - 8. DASHBOARD TAB EXTENSION
extension DashboardTab {
    var sidebarLabel: String {
        switch self {
        case .timeline: "Timeline"
        case .timeTurner: "Time Turner"
        case .dictations: "Dictations"
        case .vidshots: "Vidshots"
        case .meetings: "Meetings"
        case .meetingChat: "Chat"
        case .people: "People"
        case .insights: "Insights"
        case .dictionary: "Dictionary"
        case .models: "Models"
        case .shortcuts: "Shortcuts"
        case .settings: "Settings"
        case .about: "About"
        }
    }

    var sidebarIcon: String {
        switch self {
        case .timeline: "clock"
        case .timeTurner: "clock.arrow.circlepath"
        case .dictations: "waveform"
        case .vidshots: "viewfinder"
        case .meetings: "person.2"
        case .meetingChat: "bubble.left.and.bubble.right"
        case .people: "person.text.rectangle"
        case .insights: "chart.bar.xaxis"
        case .dictionary: "character.book.closed"
        case .models: "cpu"
        case .shortcuts: "command"
        case .settings: "gearshape"
        case .about: "info.circle"
        }
    }
}

// MARK: - 9. OPTIONAL SIDEBAR REORDER MODIFIER
struct OptionalSidebarReorderModifier: ViewModifier {
    let tab: DashboardTab
    let label: String
    @Binding var savedOrder: String

    func body(content: Content) -> some View {
        if SidebarOrder.defaults.contains(tab), SidebarSection.of(tab) != .app {
            content.modifier(SidebarReorderModifier(tab: tab, label: label, savedOrder: $savedOrder))
        } else {
            content
        }
    }
}
