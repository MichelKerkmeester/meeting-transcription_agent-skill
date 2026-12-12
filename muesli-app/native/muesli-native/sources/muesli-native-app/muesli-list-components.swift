// ───────────────────────────────────────────────────────────────
// MODULE: Muesli List Components
// ───────────────────────────────────────────────────────────────
// The keyboard list pieces of the Raycast layout, built once for every list screen: the
// shortcut model and its key cap, the one-line row, the bottom action bar and the action panel.
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI

// MARK: - 2. SHORTCUT
/// One keyboard shortcut as a list shows it and matches it. A character key is stored
/// lowercased, as AppKit reports it with the modifiers stripped.
struct MuesliShortcut: Hashable, Sendable {
    enum Key: Hashable, Sendable {
        case character(String)
        case returnKey, escape, delete, upArrow, downArrow
    }

    struct Modifiers: OptionSet, Hashable, Sendable {
        let rawValue: Int
        static let command = Modifiers(rawValue: 1 << 0)
        static let shift = Modifiers(rawValue: 1 << 1)
        static let option = Modifiers(rawValue: 1 << 2)
        static let control = Modifiers(rawValue: 1 << 3)
    }

    let key: Key
    let modifiers: Modifiers

    init(_ character: String, _ modifiers: Modifiers = []) {
        self.key = .character(character.lowercased())
        self.modifiers = modifiers
    }

    init(key: Key, _ modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    static let returnKey = MuesliShortcut(key: .returnKey)
    static let escape = MuesliShortcut(key: .escape)
    static let upArrow = MuesliShortcut(key: .upArrow)
    static let downArrow = MuesliShortcut(key: .downArrow)

    /// The glyphs a key cap row draws, modifiers first in the macOS order.
    var glyphs: [String] {
        var glyphs: [String] = []
        if modifiers.contains(.control) { glyphs.append("⌃") }
        if modifiers.contains(.option) { glyphs.append("⌥") }
        if modifiers.contains(.shift) { glyphs.append("⇧") }
        if modifiers.contains(.command) { glyphs.append("⌘") }
        switch key {
        case .character(let character): glyphs.append(character.uppercased())
        case .returnKey: glyphs.append("↵")
        case .escape: glyphs.append("esc")
        case .delete: glyphs.append("⌫")
        case .upArrow: glyphs.append("↑")
        case .downArrow: glyphs.append("↓")
        }
        return glyphs
    }

    var label: String { glyphs.joined() }

    /// Whether the menu bar already answers this shortcut. A list never takes a key a menu item
    /// owns, so the menu keeps working the same on every screen.
    func isOwned(by menu: NSMenu?) -> Bool {
        let character: String
        switch key {
        case .character(let value): character = value
        // AppKit spells a Return key equivalent as a carriage return.
        case .returnKey: character = "\r"
        default: return false
        }
        guard let menu else { return false }
        for item in menu.items {
            if let submenu = item.submenu, isOwned(by: submenu) { return true }
            let equivalent = item.keyEquivalent
            guard !equivalent.isEmpty else { continue }
            var itemModifiers = Self.modifiers(from: item.keyEquivalentModifierMask)
            // AppKit reads an uppercase key equivalent as one that needs Shift.
            if equivalent != equivalent.lowercased() { itemModifiers.insert(.shift) }
            if equivalent.lowercased() == character && itemModifiers == modifiers { return true }
        }
        return false
    }

    static func modifiers(from flags: NSEvent.ModifierFlags) -> Modifiers {
        var modifiers: Modifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.control) { modifiers.insert(.control) }
        return modifiers
    }

    /// Reads a key press. Arrows carry the function and numeric pad flags, which are not
    /// modifiers a person holds, so only the four held modifiers count.
    init?(keyCode: UInt16, characters: String?, flags: NSEvent.ModifierFlags) {
        let modifiers = Self.modifiers(from: flags)
        switch keyCode {
        case 36, 76: self.init(key: .returnKey, modifiers)
        case 53: self.init(key: .escape, modifiers)
        case 51: self.init(key: .delete, modifiers)
        case 126: self.init(key: .upArrow, modifiers)
        case 125: self.init(key: .downArrow, modifiers)
        default:
            guard let characters, let first = characters.first else { return nil }
            self.init(String(first), modifiers)
        }
    }
}

// MARK: - 3. KEY CAP
/// The Raycast key cap: one cap per shortcut, its glyphs set together ("⌘⇧M"), a Graphite fill,
/// a hairline edge, a 4 point radius and the inset top highlight the secondary buttons carry.
struct MuesliKeyCap: View {
    let glyph: String

    var body: some View {
        Text(glyph)
            .font(MuesliTheme.font(size: 11, weight: .medium))
            .foregroundStyle(MuesliTheme.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, rem(5))
            .frame(minWidth: rem(18), minHeight: rem(17))
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: rem(4))
                        .fill(Color.white.opacity(MuesliControlDepth.highlightOpacity(.edge, increasedContrast: false)))
                    RoundedRectangle(cornerRadius: rem(4))
                        .fill(MuesliTheme.surfacePrimary)
                        .padding(.top, MuesliControlDepth.lipHeight)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: rem(4))
                    .strokeBorder(MuesliTheme.listBorder, lineWidth: 1)
            }
            .fixedSize()
    }
}

/// One key cap for one shortcut, read to VoiceOver as the shortcut's text.
struct MuesliShortcutHint: View {
    let shortcut: MuesliShortcut

    var body: some View {
        MuesliKeyCap(glyph: shortcut.label)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(shortcut.label)
    }
}

// MARK: - 4. LIST ROW
/// The numbers of a Raycast list: one 36 point line per item, a 13 point title and a 56 point
/// time column.
enum MuesliListMetrics {
    static let rowHeight: CGFloat = 36
    static let titleSize: CGFloat = 13
    static let leadingTextWidth: CGFloat = 56
}

enum MuesliListIcon: Hashable {
    case symbol(String)
    case avatar(String)
}

enum MuesliListAccessory: Hashable {
    case tag(String, MuesliBadgeTone)
    case folder(String)
    case text(String)
    /// A small gray symbol, read to VoiceOver by its label.
    case symbol(String, label: String)
    case shortcut(MuesliShortcut)
}

/// The selected plate of a keyboard list: a Mist tint with the inset top highlight, so a
/// selected row is lighter than its neighbours and keeps a key-cap edge.
struct MuesliSelectionPlate: View {
    let isSelected: Bool
    var isHovering = false
    var radius: CGFloat = MuesliTheme.cornerMedium

    var body: some View {
        ZStack {
            if isSelected {
                RoundedRectangle(cornerRadius: radius)
                    .fill(Color.white.opacity(MuesliControlDepth.highlightOpacity(.edge, increasedContrast: false)))
                RoundedRectangle(cornerRadius: radius)
                    .fill(MuesliTheme.backgroundRaised)
                    .padding(.top, MuesliControlDepth.lipHeight)
                RoundedRectangle(cornerRadius: radius)
                    .fill(MuesliTheme.accent.opacity(MuesliTheme.accentTintRest))
                    .padding(.top, MuesliControlDepth.lipHeight)
            } else if isHovering {
                RoundedRectangle(cornerRadius: radius)
                    .fill(MuesliTheme.backgroundHover)
            }
        }
        .allowsHitTesting(false)
    }
}

/// One line per item: a 16 point icon, the title, an optional subtitle and the accessories on
/// the right. A click selects, a double click or return runs the primary action.
struct MuesliListRow: View {
    let icon: MuesliListIcon?
    let title: String
    var subtitle: String? = nil
    /// Words of a search to tint in the subtitle, so a reader sees why a row came back.
    var subtitleHighlights: [String] = []
    /// A gray accessory before the icon in tabular figures, such as the time of a timeline row.
    var leadingText: String? = nil
    var accessories: [MuesliListAccessory] = []
    let isSelected: Bool
    var accessibilityHint: String = "Open"
    let onSelect: () -> Void
    let onActivate: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: rem(10)) {
            if let leadingText {
                Text(leadingText)
                    .font(MuesliTheme.font(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .lineLimit(1)
                    .frame(width: rem(MuesliListMetrics.leadingTextWidth), alignment: .leading)
            }
            if let icon {
                iconView(icon)
            }
            Text(title)
                .font(MuesliTheme.font(size: MuesliListMetrics.titleSize, weight: .medium))
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            if let subtitle, !subtitle.isEmpty {
                subtitleText(subtitle)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: rem(8))
            HStack(spacing: rem(8)) {
                ForEach(accessories, id: \.self) { accessory in
                    accessoryView(accessory)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
        }
        .padding(.horizontal, rem(10))
        .frame(maxWidth: .infinity, minHeight: rem(MuesliListMetrics.rowHeight), alignment: .leading)
        .background(MuesliSelectionPlate(isSelected: isSelected, isHovering: isHovering, radius: rem(7)))
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onActivate)
        .simultaneousGesture(TapGesture().onEnded { onSelect() })
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onActivate)
        .accessibilityHint(accessibilityHint)
    }

    private func subtitleText(_ subtitle: String) -> Text {
        guard !subtitleHighlights.isEmpty else { return Text(subtitle) }
        return Text(SearchExcerptHighlight.attributed(subtitle, terms: subtitleHighlights,
                                                      background: MuesliTheme.surfaceSelected))
    }

    @ViewBuilder
    private func iconView(_ icon: MuesliListIcon) -> some View {
        switch icon {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: rem(12), weight: .medium))
                .foregroundStyle(MuesliTheme.textSecondary)
                .frame(width: rem(15), height: rem(15))
                .accessibilityHidden(true)
        case .avatar(let name):
            Text(Self.initials(name))
                .font(MuesliTheme.font(size: 11, weight: .semibold))
                .foregroundStyle(MuesliTheme.textPrimary)
                .frame(width: rem(16), height: rem(16))
                .background(MuesliTheme.surfaceSelected, in: Circle())
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func accessoryView(_ accessory: MuesliListAccessory) -> some View {
        switch accessory {
        case .tag(let text, let tone):
            MuesliBadge(text: text, tone: tone, neutralInk: MuesliTheme.textSecondary)
        case .folder(let name):
            MuesliBadge(text: name, tone: .neutral, neutralInk: MuesliTheme.textSecondary)
                .accessibilityLabel("Folder \(name)")
        case .text(let text):
            Text(text)
                .font(MuesliTheme.metadata())
                .monospacedDigit()
                .foregroundStyle(MuesliTheme.textTertiary)
                .lineLimit(1)
        case .symbol(let name, let label):
            Image(systemName: name)
                .font(.system(size: rem(11), weight: .medium))
                .foregroundStyle(MuesliTheme.textTertiary)
                .help(label)
                .accessibilityLabel(label)
        case .shortcut(let shortcut):
            MuesliShortcutHint(shortcut: shortcut)
        }
    }

    static func initials(_ name: String) -> String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

/// A small gray section header, as Raycast lists draw them.
struct MuesliListSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(MuesliTheme.metadata())
            .foregroundStyle(MuesliTheme.textTertiary)
            .padding(.leading, rem(10))
            .padding(.top, rem(10))
            .padding(.bottom, rem(3))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - 4b. SEARCH BAR
/// The label of a scope menu in a search bar: Raycast's dropdown accessory, "All meetings ▾".
struct MuesliScopeChipLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(MuesliTheme.font(size: 12))
            .foregroundStyle(MuesliTheme.textSecondary)
            .lineLimit(1)
    }
}

extension View {
    /// The top of a list screen: one 48 point line with the search field and its accessories, and
    /// a Graphite hairline under it.
    func muesliListSearchBar() -> some View {
        self
            .padding(.horizontal, rem(16))
            .frame(height: rem(48))
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                Rectangle().fill(MuesliTheme.listHairline).frame(height: 1).allowsHitTesting(false)
            }
    }

    /// A menu drawn as the small scope chip on the right of a search bar: a raised fill, a Slate
    /// edge, a 6 point radius and a small down chevron. A borderless menu draws only its label,
    /// so the chip is drawn around it.
    func muesliScopeChip() -> some View {
        self
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.leading, rem(8))
            .padding(.trailing, rem(20))
            .frame(minHeight: rem(22))
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.down")
                    .font(.system(size: rem(8), weight: .bold))
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .padding(.trailing, rem(8))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(6)))
            .overlay {
                RoundedRectangle(cornerRadius: rem(6))
                    .strokeBorder(MuesliTheme.listBorder, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - 5. ACTION BAR
/// The bottom edge of a list screen: a count or a toast on the left, as Raycast draws it; on the
/// right an optional second action, the selected item's primary action with its return key,
/// Ask and Actions. `title` names the screen to VoiceOver; `detail`, when given, is the visible
/// label in its place, such as "9 meetings".
struct MuesliActionBar: View {
    let title: String
    var detail: String? = nil
    var toast: String? = nil
    /// A standing invitation with its own buttons, shown in place of the label while no toast shows.
    var notice: AnyView? = nil
    var secondaryLabel: String? = nil
    var secondaryShortcut: MuesliShortcut? = nil
    var onSecondary: () -> Void = {}
    var primaryLabel: String? = nil
    var onPrimary: () -> Void = {}
    var onAsk: (() -> Void)? = nil
    var onActions: () -> Void
    /// A panel of its own names Escape last, "Close esc", as Raycast's window does.
    var onClose: (() -> Void)? = nil

    static let height: CGFloat = 38

    var body: some View {
        HStack(spacing: rem(10)) {
            if toast == nil, let notice {
                notice
                    .layoutPriority(-1)
            } else if let toast {
                Text(toast)
                    .font(MuesliTheme.font(size: 12))
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityAddTraits(.updatesFrequently)
            } else {
                Text(detail ?? title)
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
            }
            Spacer(minLength: rem(8))
            if let secondaryLabel, let secondaryShortcut {
                barButton(secondaryLabel, shortcut: secondaryShortcut, ink: MuesliTheme.textTertiary, action: onSecondary)
                barDivider
            }
            if let primaryLabel {
                barButton(primaryLabel, shortcut: .returnKey, ink: MuesliTheme.textPrimary, action: onPrimary)
                barDivider
            }
            if let onAsk {
                barButton("Ask", shortcut: MuesliShortcut("j", .command), ink: MuesliTheme.textTertiary, action: onAsk)
                barDivider
            }
            barButton("Actions", shortcut: MuesliShortcut("k", .command), ink: MuesliTheme.textTertiary, action: onActions)
            if let onClose {
                barDivider
                barButton("Close", shortcut: .escape, ink: MuesliTheme.textTertiary, action: onClose)
            }
        }
        .padding(.leading, rem(12))
        .padding(.trailing, rem(6))
        .frame(height: rem(Self.height))
        .frame(maxWidth: .infinity)
        .background(MuesliTheme.backgroundRaised)
        .overlay(alignment: .top) {
            Rectangle().fill(MuesliTheme.listHairline).frame(height: 1).allowsHitTesting(false)
        }
    }

    private var barDivider: some View {
        Rectangle()
            .fill(MuesliTheme.listBorder)
            .frame(width: 1, height: rem(16))
            .accessibilityHidden(true)
    }

    private func barButton(_ label: String, shortcut: MuesliShortcut, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: rem(6)) {
                Text(label)
                    .font(MuesliTheme.font(size: 12))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                MuesliShortcutHint(shortcut: shortcut)
            }
            .padding(.horizontal, rem(4))
            .frame(minHeight: rem(28))
            .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .fixedSize()
        .accessibilityLabel("\(label), \(shortcut.label)")
    }
}

// MARK: - 6. ACTIONS
/// One command of a list item or screen, as the action panel lists it.
struct MuesliAction: Identifiable {
    enum Role { case normal, destructive }

    let id: String
    let title: String
    let symbol: String
    var shortcut: MuesliShortcut? = nil
    var role: Role = .normal
    var isEnabled = true
    /// Drawn but never matched by the panel: a menu item runs the same command with this key.
    var shortcutIsMenuOwned = false
    /// A second page the action opens instead of running, such as the folder list of a move.
    var children: [MuesliActionSection]? = nil
    var perform: () -> Void = {}
}

struct MuesliActionSection: Identifiable {
    let id: String
    var title: String? = nil
    let actions: [MuesliAction]
}

enum MuesliActionPanelLogic {
    /// The sections whose actions match every word of the query, in their own order. An empty
    /// query keeps everything; a section left with no match is dropped.
    static func filtered(_ sections: [MuesliActionSection], query: String) -> [MuesliActionSection] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return sections }
        return sections.compactMap { section in
            let matching = section.actions.filter { action in
                words.allSatisfy { action.title.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
            }
            guard !matching.isEmpty else { return nil }
            return MuesliActionSection(id: section.id, title: section.title, actions: matching)
        }
    }

    static func flattened(_ sections: [MuesliActionSection]) -> [MuesliAction] {
        sections.flatMap(\.actions)
    }

    /// The enabled action that answers a shortcut. A shortcut a menu item owns is left to the menu.
    static func action(for shortcut: MuesliShortcut, in sections: [MuesliActionSection]) -> MuesliAction? {
        flattened(sections).first { $0.shortcut == shortcut && $0.isEnabled && !$0.shortcutIsMenuOwned }
    }

    /// The first action that can run, which the panel selects when it opens or its filter changes.
    static func firstEnabledID(in sections: [MuesliActionSection]) -> String? {
        flattened(sections).first(where: \.isEnabled)?.id
    }

    /// The next enabled action up or down from the current one, staying put at either end.
    static func moved(_ current: String?, in sections: [MuesliActionSection], by offset: Int) -> String? {
        let enabled = flattened(sections).filter(\.isEnabled).map(\.id)
        return MuesliListSelection.moved(current, in: enabled, by: offset)
    }
}

/// The open state of one screen's action panel: the page stack of second-level choices, the
/// filter text and the keyboard selection. Each screen keeps one and hands it its root actions.
struct MuesliActionPanelState {
    struct Page {
        let title: String
        let sections: [MuesliActionSection]
    }

    var isOpen = false
    var query = ""
    var selection: String?
    var pages: [Page] = []

    var pageTitle: String? { pages.last?.title }

    mutating func open() {
        pages = []
        query = ""
        selection = nil
        isOpen = true
    }

    mutating func close() {
        isOpen = false
        pages = []
        query = ""
        selection = nil
    }

    func currentSections(root: [MuesliActionSection]) -> [MuesliActionSection] {
        pages.last?.sections ?? root
    }

    func visibleSections(root: [MuesliActionSection]) -> [MuesliActionSection] {
        MuesliActionPanelLogic.filtered(currentSections(root: root), query: query)
    }

    /// The highlighted action: the stored one while it is shown and enabled, else the first that can run.
    func selectedID(root: [MuesliActionSection]) -> String? {
        let sections = visibleSections(root: root)
        if let selection, MuesliActionPanelLogic.flattened(sections).contains(where: { $0.id == selection && $0.isEnabled }) {
            return selection
        }
        return MuesliActionPanelLogic.firstEnabledID(in: sections)
    }

    mutating func move(by offset: Int, root: [MuesliActionSection]) {
        selection = MuesliActionPanelLogic.moved(selectedID(root: root), in: visibleSections(root: root), by: offset)
    }

    /// Runs an action from the panel. One with choices opens them as a page and keeps the panel
    /// open; any other closes the panel and comes back for the screen to perform.
    mutating func run(_ action: MuesliAction) -> MuesliAction? {
        guard action.isEnabled else { return nil }
        if let children = action.children {
            pages.append(Page(title: action.title.replacingOccurrences(of: "…", with: ""), sections: children))
            query = ""
            selection = nil
            isOpen = true
            return nil
        }
        close()
        return action
    }

    /// Escape: a page steps back to the one before it; the first page closes the panel.
    mutating func back() {
        if pages.isEmpty {
            close()
        } else {
            pages.removeLast()
            query = ""
            selection = nil
        }
    }
}

// MARK: - 7. ACTION PANEL
/// The list of every action for the selected item: sections, icons and shortcuts, filtered by
/// typing in its own field. The owner routes the arrow keys, return and escape to it.
struct MuesliActionPanel: View {
    var pageTitle: String? = nil
    let sections: [MuesliActionSection]
    let selectedID: String?
    @Binding var query: String
    let onRun: (MuesliAction) -> Void
    @FocusState private var queryFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            TextField("", text: $query)
                .textFieldStyle(.plain)
                .focused($queryFocused)
                .muesliField(pageTitle.map { "\($0)…" } ?? "Search actions…", value: query,
                             isFocused: queryFocused, font: MuesliTheme.font(size: 13),
                             accessibilityLabel: "Search for actions", chrome: .bare)
                .padding(.horizontal, rem(10))
                .frame(height: rem(34))
                .accessibilityIdentifier("actionPanel.query")
            Rectangle().fill(MuesliTheme.listHairline).frame(height: 1)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if sections.isEmpty {
                            Text("No matching actions")
                                .font(MuesliTheme.callout())
                                .foregroundStyle(MuesliTheme.textTertiary)
                                .padding(rem(10))
                        }
                        ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                            if index > 0 {
                                Rectangle().fill(MuesliTheme.listHairline).frame(height: 1)
                                    .padding(.vertical, rem(4))
                                    .accessibilityHidden(true)
                            }
                            ForEach(section.actions) { action in
                                row(action).id(action.id)
                            }
                        }
                    }
                    .padding(rem(6))
                }
                .frame(maxHeight: rem(340))
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: selectedID) { _, id in
                    guard let id else { return }
                    proxy.scrollTo(id)
                }
            }
        }
        .frame(width: rem(330))
        .background(MuesliTheme.backgroundRaised, in: RoundedRectangle(cornerRadius: rem(12)))
        .overlay {
            RoundedRectangle(cornerRadius: rem(12))
                .strokeBorder(MuesliTheme.listBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: rem(12)))
        .shadow(color: .black.opacity(0.8), radius: rem(25), y: rem(18))
        .onAppear { queryFocused = true }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(pageTitle ?? "Actions")
    }

    private func row(_ action: MuesliAction) -> some View {
        let selected = action.id == selectedID
        let ink: Color = !action.isEnabled
            ? MuesliTheme.textTertiary
            : (action.role == .destructive ? MuesliTheme.destructiveText : MuesliTheme.textPrimary)
        return Button {
            onRun(action)
        } label: {
            HStack(spacing: rem(10)) {
                Image(systemName: action.symbol)
                    .font(.system(size: rem(12), weight: .medium))
                    .foregroundStyle(!action.isEnabled ? MuesliTheme.textTertiary
                                     : (action.role == .destructive ? MuesliTheme.destructiveText : MuesliTheme.textSecondary))
                    .frame(width: rem(15))
                    .accessibilityHidden(true)
                Text(action.title)
                    .font(MuesliTheme.font(size: 13, weight: .medium))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                Spacer(minLength: rem(8))
                // Return runs the highlighted row, so it shows the return key, as Raycast does.
                if selected {
                    MuesliShortcutHint(shortcut: .returnKey)
                } else if let shortcut = action.shortcut {
                    MuesliShortcutHint(shortcut: shortcut)
                } else if action.children != nil {
                    Image(systemName: "chevron.right")
                        .font(.system(size: rem(10), weight: .semibold))
                        .foregroundStyle(MuesliTheme.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, rem(10))
            .frame(maxWidth: .infinity, minHeight: rem(32), alignment: .leading)
            .background(MuesliSelectionPlate(isSelected: selected, radius: rem(7)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!action.isEnabled)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
