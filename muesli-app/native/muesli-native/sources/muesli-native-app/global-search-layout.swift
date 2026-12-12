// ───────────────────────────────────────────────────────────────
// MODULE: Global Search Layout
// ───────────────────────────────────────────────────────────────
// The keyboard list of the global search panel: the scope menu beside the search field, what one
// result row shows, which actions the panel lists and the keys the panel answers itself.
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. SHORTCUTS
enum GlobalSearchShortcuts {
    /// Return opens the selected result, or the meetings of the selected person.
    static let primary = MuesliShortcut.returnKey
    static let actions = MeetingsBottomEdge.actionsShortcut

    /// Every key the panel answers itself. None may belong to a menu item.
    static let listShortcuts: [MuesliShortcut] = [actions]
}

// MARK: - 3. SCOPE
/// What the search covers: everything, one kind of result, or the People directory. The scope
/// menu beside the search field lists them in the order the chips once did.
enum GlobalSearchScope: Hashable {
    case all
    case kind(GlobalSearchKind)
    case people

    /// All first, then every kind, with People right after Meetings.
    static var options: [GlobalSearchScope] {
        var options: [GlobalSearchScope] = [.all]
        for kind in GlobalSearchKind.allCases {
            options.append(.kind(kind))
            if kind == .meeting { options.append(.people) }
        }
        return options
    }

    init(_ request: GlobalSearchRequest) {
        if request.showsPeople {
            self = .people
        } else if let kind = request.kind {
            self = .kind(kind)
        } else {
            self = .all
        }
    }

    var label: String {
        switch self {
        case .all: return "All"
        case .kind(let kind): return kind.searchLabel
        case .people: return "People"
        }
    }

    var symbol: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .kind(let kind): return kind.listSymbol
        case .people: return "person.crop.circle"
        }
    }

    /// The request with this scope chosen. A chosen person is dropped, and People also clears the
    /// app filter it does not use, as the chips did.
    func applied(to request: GlobalSearchRequest) -> GlobalSearchRequest {
        var request = request
        request.person = nil
        switch self {
        case .all:
            request.showsPeople = false
            request.kind = nil
        case .kind(let kind):
            request.showsPeople = false
            request.kind = kind
        case .people:
            request.showsPeople = true
            request.kind = .meeting
            request.app = ""
        }
        return request
    }
}

// MARK: - 4. ROWS
/// One result as one line: the kind icon, the title, the excerpt as the subtitle and the app,
/// a text-only mark and the date on the right.
struct GlobalSearchRow: Equatable {
    let id: String
    let icon: MuesliListIcon
    let title: String
    let subtitle: String
    let accessories: [MuesliListAccessory]
}

enum GlobalSearchRowLogic {
    static func row(
        for result: GlobalSearchResult,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> GlobalSearchRow {
        var accessories: [MuesliListAccessory] = []
        if !result.appName.isEmpty { accessories.append(.text(result.appName)) }
        if result.kind == .screenHistory && !result.mediaAvailable { accessories.append(.tag("Text only", .neutral)) }
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        style.locale = locale
        style.timeZone = timeZone
        accessories.append(.text(result.date.formatted(style)))
        return GlobalSearchRow(
            id: result.id,
            icon: .symbol(result.kind.listSymbol),
            title: result.title.isEmpty ? result.kind.searchLabel : result.title,
            subtitle: result.excerpt.replacingOccurrences(of: "\n", with: " "),
            accessories: accessories
        )
    }

    /// The bar's left side: how many rows the list holds and whether there are more.
    static func countLine(count: Int, showsPeopleList: Bool, hasPerson: Bool, hasMore: Bool) -> String {
        if hasPerson && hasMore { return "\(count) meetings · more available" }
        if !showsPeopleList && !hasPerson && count == 100 { return "Top 100 results · narrow your search for more" }
        if showsPeopleList { return count == 1 ? "1 person" : "\(count) people" }
        return count == 1 ? "1 result" : "\(count) results"
    }

    /// The results with each kind kept together, the kinds in the order their best result came
    /// back and each kind's results in their own order, so the list reads in kind sections and the
    /// arrow keys walk it as drawn.
    static func groupedByKind(_ results: [GlobalSearchResult]) -> [GlobalSearchResult] {
        sections(results).flatMap(\.results)
    }

    /// One section per kind, in the order the kind first appears.
    static func sections(_ results: [GlobalSearchResult]) -> [(kind: GlobalSearchKind, results: [GlobalSearchResult])] {
        var order: [GlobalSearchKind] = []
        var byKind: [GlobalSearchKind: [GlobalSearchResult]] = [:]
        for result in results {
            if byKind[result.kind] == nil { order.append(result.kind) }
            byKind[result.kind, default: []].append(result)
        }
        return order.map { ($0, byKind[$0] ?? []) }
    }
}

// MARK: - 5. ACTIONS
/// One command of the panel as the action panel lists it, without what it does.
struct GlobalSearchActionItem: Equatable {
    enum ID: Equatable {
        case open, showMeetings, copyText, backToResults, backToPeople, showMore
        case scope(GlobalSearchScope)
        case period(GlobalSearchPeriod)
    }

    let id: ID
    let title: String
    let symbol: String
    var shortcut: MuesliShortcut? = nil
    var isEnabled = true
}

/// Where the panel stands when the action panel opens.
struct GlobalSearchActionContext: Equatable {
    var scope: GlobalSearchScope = .all
    var period: GlobalSearchPeriod = .all
    var hasSelection = false
    var showsPeopleList = false
    var hasPerson = false
    var hasMore = false
    var isPreviewing = false
    var canCopyPreview = false
}

enum GlobalSearchActionLogic {
    static let scopeTitle = "Search in…"
    static let periodTitle = "Date range…"
    static let appFilterTitle = "Filter by app…"

    /// The first section: what Return does, then the ways back. A preview offers its copy first.
    static func primary(_ context: GlobalSearchActionContext) -> [GlobalSearchActionItem] {
        if context.isPreviewing {
            return [
                GlobalSearchActionItem(id: .copyText, title: "Copy text", symbol: "doc.on.doc",
                                       isEnabled: context.canCopyPreview),
                GlobalSearchActionItem(id: .backToResults, title: "Back to results", symbol: "chevron.left"),
            ]
        }
        var items: [GlobalSearchActionItem] = []
        if context.showsPeopleList {
            items.append(GlobalSearchActionItem(id: .showMeetings, title: "Show meetings", symbol: "person.2",
                                                shortcut: GlobalSearchShortcuts.primary, isEnabled: context.hasSelection))
        } else {
            items.append(GlobalSearchActionItem(id: .open, title: "Open", symbol: "arrow.up.right.square",
                                                shortcut: GlobalSearchShortcuts.primary, isEnabled: context.hasSelection))
        }
        if context.hasPerson {
            items.append(GlobalSearchActionItem(id: .backToPeople, title: "Back to people", symbol: "chevron.left"))
        }
        if context.hasMore {
            items.append(GlobalSearchActionItem(id: .showMore, title: "Show more meetings", symbol: "ellipsis"))
        }
        return items
    }

    /// The scope choices, the current one checked.
    static func scopes(_ context: GlobalSearchActionContext) -> [GlobalSearchActionItem] {
        GlobalSearchScope.options.map { scope in
            GlobalSearchActionItem(id: .scope(scope), title: scope.label,
                                   symbol: scope == context.scope ? "checkmark" : scope.symbol)
        }
    }

    /// The date ranges, the current one checked. The People list has none, as it had no picker.
    static func periods(_ context: GlobalSearchActionContext) -> [GlobalSearchActionItem] {
        guard !context.showsPeopleList || context.hasPerson else { return [] }
        return GlobalSearchPeriod.allCases.map { period in
            GlobalSearchActionItem(id: .period(period), title: period.rawValue,
                                   symbol: period == context.period ? "checkmark" : "calendar")
        }
    }
}

// MARK: - 6. KEYS
enum GlobalSearchKeyLogic {
    enum Outcome: Equatable {
        /// Left to the search field, which moves the selection, opens and closes the panel itself.
        case passThrough
        case toggleActions
        case action(MuesliShortcut)
    }

    /// What a key does while the action panel is closed. The search field keeps the arrows,
    /// Return and Escape, so typing and the IME behave as before.
    static func outcome(for command: MuesliListCommand) -> Outcome {
        switch command {
        case .moveUp, .moveDown, .activate, .escape:
            return .passThrough
        case .shortcut(let shortcut):
            return shortcut == GlobalSearchShortcuts.actions ? .toggleActions : .action(shortcut)
        }
    }
}
