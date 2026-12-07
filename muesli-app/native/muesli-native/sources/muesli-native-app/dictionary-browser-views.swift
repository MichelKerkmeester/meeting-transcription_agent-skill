// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Browser Views
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. DICTIONARY BROWSER METRICS
enum DictionaryBrowserMetrics {
    static let selectionWidth: CGFloat = 22
    static let tagsWidth: CGFloat = 150
    static let visibleChipLimit = 2
}

// MARK: - 3. DICTIONARY BROWSER STATE
@MainActor
final class DictionaryBrowserState: ObservableObject {
    static let shared = DictionaryBrowserState()
    @Published var query = DictionaryQuery()
}

// MARK: - 4. MUESLI CONTROLLER
@MainActor
extension MuesliController {
    func removeCustomWords(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        updateConfig { $0.customWords = DictionaryEdits.removing(ids: ids, from: $0.customWords) }
    }

    func addTag(_ tag: String, toCustomWords ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        updateConfig { $0.customWords = DictionaryEdits.adding(tag: tag, to: ids, in: $0.customWords) }
    }

    func removeTag(_ tag: String, fromCustomWords ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        updateConfig { $0.customWords = DictionaryEdits.removing(tag: tag, from: ids, in: $0.customWords) }
    }
}

// MARK: - 5. DICTIONARY BROWSER BAR
struct DictionaryBrowserBar: View {
    @Binding var query: DictionaryQuery
    let tagCounts: [DictionaryTagCount]
    let visibleCount: Int
    let totalCount: Int
    let selectedCount: Int
    let onAddTagToSelection: (String) -> Void
    let onDeleteSelection: () -> Void
    let onClearSelection: () -> Void

    @State private var isAddingTag = false

    private var tagSelection: Binding<DictionaryTagFilter> {
        Binding(
            get: { DictionaryBrowser.displayedTagFilter(query.tag, tagCounts: tagCounts) },
            set: { query.tag = $0 }
        )
    }

    private func barButton(_ title: String, tint: Color = MuesliTheme.textPrimary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(MuesliTheme.caption())
                .foregroundStyle(tint)
                .padding(.horizontal, MuesliTheme.spacing8)
                .padding(.vertical, MuesliTheme.spacing4)
        }
        .buttonStyle(.muesli(.secondary))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing8) {
            HStack(spacing: MuesliTheme.spacing8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .accessibilityHidden(true)
                TextField("Search words and replacements", text: $query.search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: .infinity)
                Picker("Sort", selection: $query.sort) {
                    ForEach(DictionarySort.allCases) { sort in
                        Text(sort.title).tag(sort)
                    }
                }
                .fixedSize()
            }
            HStack(spacing: MuesliTheme.spacing8) {
                Picker("Replacement", selection: $query.replacement) {
                    ForEach(DictionaryReplacementFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .labelsHidden()
                .fixedSize()
                Picker("Threshold", selection: $query.threshold) {
                    ForEach(DictionaryThresholdFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
                .labelsHidden()
                .fixedSize()
                Picker("Tag", selection: tagSelection) {
                    Text("All tags").tag(DictionaryTagFilter.all)
                    Text("Untagged").tag(DictionaryTagFilter.untagged)
                    ForEach(tagCounts, id: \.tag) { entry in
                        Text("\(entry.tag) (\(entry.count))").tag(DictionaryTagFilter.tag(entry.tag))
                    }
                }
                .labelsHidden()
                .fixedSize()
                if query.isFiltering {
                    barButton("Clear filters") { query.clearFilters() }
                }
                Spacer(minLength: MuesliTheme.spacing8)
                Text(DictionaryBrowser.countLabel(visible: visibleCount, total: totalCount))
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(1)
            }
            if selectedCount > 0 {
                HStack(spacing: MuesliTheme.spacing8) {
                    Text("\(selectedCount) selected")
                        .font(MuesliTheme.captionMedium())
                        .foregroundStyle(MuesliTheme.textPrimary)
                    barButton("Add tag") { isAddingTag = true }
                        .popover(isPresented: $isAddingTag, arrowEdge: .bottom) {
                            DictionaryTagEditor(
                                tags: [],
                                allTags: tagCounts.map(\.tag),
                                onAdd: { tag in
                                    onAddTagToSelection(tag)
                                    isAddingTag = false
                                },
                                onRemove: { _ in }
                            )
                        }
                    barButton("Delete", tint: MuesliTheme.recording, action: onDeleteSelection)
                    barButton("Clear selection", action: onClearSelection)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, MuesliTheme.spacing16)
        .padding(.vertical, MuesliTheme.spacing12)
    }
}

// MARK: - 6. DICTIONARY SELECTION TOGGLE
struct DictionarySelectionToggle: View {
    let isOn: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isOn ? "checkmark.square.fill" : "square")
                .font(.system(size: 14))
                .foregroundStyle(isOn ? MuesliTheme.accent : MuesliTheme.textTertiary)
                .frame(width: DictionaryBrowserMetrics.selectionWidth, height: DictionaryBrowserMetrics.selectionWidth)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "Selected" : "Not selected")
    }
}

// MARK: - 7. DICTIONARY TAGS CELL
struct DictionaryTagsCell: View {
    let tags: [String]
    let allTags: [String]
    let onAdd: (String) -> Void
    let onRemove: (String) -> Void

    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            HStack(spacing: MuesliTheme.spacing4) {
                if tags.isEmpty {
                    Image(systemName: "tag")
                        .font(.system(size: 11))
                        .foregroundStyle(MuesliTheme.textTertiary)
                } else {
                    ForEach(Array(tags.prefix(DictionaryBrowserMetrics.visibleChipLimit)), id: \.self) { tag in
                        Text(tag)
                            .font(MuesliTheme.metadata())
                            .foregroundStyle(MuesliTheme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(MuesliTheme.surfacePrimary)
                            .clipShape(Capsule())
                    }
                    if tags.count > DictionaryBrowserMetrics.visibleChipLimit {
                        Text("+\(tags.count - DictionaryBrowserMetrics.visibleChipLimit)")
                            .font(MuesliTheme.metadata())
                            .foregroundStyle(MuesliTheme.textTertiary)
                            .fixedSize()
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(width: DictionaryBrowserMetrics.tagsWidth, alignment: .leading)
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            DictionaryTagEditor(tags: tags, allTags: allTags, onAdd: onAdd, onRemove: onRemove)
        }
        .help("Edit tags")
        .accessibilityLabel("Edit tags")
        .accessibilityValue(tags.isEmpty ? "No tags" : tags.joined(separator: ", "))
    }
}

// MARK: - 8. DICTIONARY TAG EDITOR
struct DictionaryTagEditor: View {
    let tags: [String]
    let allTags: [String]
    let onAdd: (String) -> Void
    let onRemove: (String) -> Void

    @State private var draft = ""

    private var unusedTags: [String] {
        let carried = Set(tags.map { $0.lowercased() })
        return allTags.filter { !carried.contains($0.lowercased()) }
    }

    private func submitDraft() {
        let cleaned = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""
        guard !cleaned.isEmpty else { return }
        onAdd(cleaned)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            if !tags.isEmpty {
                VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: MuesliTheme.spacing4) {
                            Text(tag)
                                .font(MuesliTheme.caption())
                                .foregroundStyle(MuesliTheme.textPrimary)
                                .lineLimit(1)
                            Button {
                                onRemove(tag)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(MuesliTheme.textTertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove tag \(tag)")
                            .accessibilityLabel("Remove tag \(tag)")
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(MuesliTheme.surfacePrimary)
                        .clipShape(Capsule())
                    }
                }
            }
            TextField("New tag", text: $draft)
                .textFieldStyle(.roundedBorder)
                .onSubmit(submitDraft)
            if !unusedTags.isEmpty {
                Text("Existing tags")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textTertiary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(unusedTags, id: \.self) { tag in
                            Button {
                                onAdd(tag)
                            } label: {
                                Text(tag)
                                    .font(MuesliTheme.caption())
                                    .foregroundStyle(MuesliTheme.textPrimary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 3)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add tag \(tag)")
                        }
                    }
                }
                .frame(height: min(CGFloat(unusedTags.count) * 24, 168))
            }
        }
        .padding(MuesliTheme.spacing16)
        .frame(width: 240)
    }
}

// MARK: - 9. DICTIONARY FILTER EMPTY STATE
struct DictionaryFilterEmptyState: View {
    let onClear: () -> Void

    var body: some View {
        VStack(spacing: MuesliTheme.spacing8) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 28))
                .foregroundStyle(MuesliTheme.textTertiary)
            Text("No words match")
                .font(MuesliTheme.body())
                .foregroundStyle(MuesliTheme.textSecondary)
            Text("Change the search or clear the filters.")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textTertiary)
            Button(action: onClear) {
                Text("Clear filters")
                    .font(MuesliTheme.caption())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .padding(.horizontal, MuesliTheme.spacing8)
                    .padding(.vertical, MuesliTheme.spacing4)
            }
            .buttonStyle(.muesli(.secondary))
        }
        .frame(maxWidth: .infinity)
        .padding(MuesliTheme.spacing32)
    }
}
