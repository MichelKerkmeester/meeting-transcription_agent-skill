// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Browser Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@MainActor
@Suite("Dictionary browser")
struct DictionaryBrowserTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
    }

    private var words: [CustomWord] {
        [
            CustomWord(id: id(1), word: "zebra", replacement: nil),
            CustomWord(id: id(2), word: "Caivex", replacement: "Caivex", matchingThreshold: 0.92, tags: ["Client"]),
            CustomWord(id: id(3), word: "éclair", replacement: "Eclair", matchingThreshold: 0.70, addedAt: t0.addingTimeInterval(100), tags: ["Food"]),
            CustomWord(id: id(4), word: "barter deal", replacement: "Barter", addedAt: t0, tags: ["client"]),
            CustomWord(id: id(5), word: "Barter", replacement: "", addedAt: t0.addingTimeInterval(100)),
        ]
    }

    private func shown(_ change: (inout DictionaryQuery) -> Void) -> [String] {
        var query = DictionaryQuery()
        query.sort = .oldest
        change(&query)
        return DictionaryBrowser.visible(words, query: query).map(\.word)
    }

    private func fixture() throws -> (MuesliController, ConfigStore, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let database = DictationStore(databaseURL: root.appendingPathComponent("test.db"))
        try database.migrateIfNeeded()
        let store = makeTestConfigStore(supportDirectory: root)
        store.save(AppConfig())
        return (MuesliController(runtime: .init(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
                                dictationStore: database, configStore: store), store, root)
    }

    @Test("Sorting by date treats undated words as the oldest")
    func sortByDateTreatsUndatedWordsAsOldest() {
        #expect(DictionaryBrowser.sorted(words, by: .oldest).map(\.word) == ["zebra", "Caivex", "barter deal", "éclair", "Barter"])
        #expect(DictionaryBrowser.sorted(words, by: .newest).map(\.word) == ["Barter", "éclair", "barter deal", "Caivex", "zebra"])
        #expect(DictionaryQuery().sort == .newest)
        #expect(DictionarySort.allCases.map(\.title) == ["Recently added", "Oldest first", "A to Z", "Z to A"])
    }

    @Test("Letter sorts ignore case and diacritics")
    func sortByLetterIgnoresCaseAndDiacritics() {
        #expect(shown { $0.sort = .alphabetical } == ["Barter", "barter deal", "Caivex", "éclair", "zebra"])
        #expect(shown { $0.sort = .reverseAlphabetical } == ["zebra", "éclair", "Caivex", "barter deal", "Barter"])
        let echo = [CustomWord(word: "Echo", replacement: nil), CustomWord(word: "echo", replacement: nil)]
        #expect(DictionaryBrowser.sorted(echo, by: .alphabetical).map(\.word) == ["Echo", "echo"])
        #expect(DictionaryBrowser.sorted(echo, by: .reverseAlphabetical).map(\.word) == ["Echo", "echo"])
    }

    @Test("Search matches the word and the replacement")
    func searchMatchesWordAndReplacement() {
        #expect(shown { $0.search = "BART" } == ["barter deal", "Barter"])
        #expect(shown { $0.search = " eclair " } == ["éclair"])
        #expect(shown { $0.search = "Barter" } == ["barter deal", "Barter"])
        #expect(shown { $0.search = "   " }.count == 5)
        #expect(shown { $0.search = "nomatch" }.isEmpty)
        let renamed = [CustomWord(word: "kvex", replacement: "Caivex"), CustomWord(word: "other", replacement: nil)]
        var renamedQuery = DictionaryQuery()
        renamedQuery.search = " CAIVEX "
        #expect(DictionaryBrowser.visible(renamed, query: renamedQuery).map(\.word) == ["kvex"])
    }

    @Test("The replacement filter splits plain words")
    func replacementFilterSplitsPlainWords() {
        #expect(shown { $0.replacement = .withReplacement } == ["Caivex", "barter deal", "éclair"])
        #expect(shown { $0.replacement = .plain } == ["zebra", "Barter"])
        var plainQuery = DictionaryQuery()
        plainQuery.replacement = .plain
        #expect(DictionaryBrowser.matches(CustomWord(word: "empty", replacement: ""), query: plainQuery))
    }

    @Test("The threshold filter compares with the default")
    func thresholdFilterComparesWithTheDefault() {
        #expect(shown { $0.threshold = .strict } == ["Caivex"])
        #expect(shown { $0.threshold = .standard } == ["zebra", "barter deal", "Barter"])
        #expect(shown { $0.threshold = .loose } == ["éclair"])
        #expect(Int((CustomWord(word: "x", replacement: nil).matchingThreshold * 100).rounded()) == DictionaryBrowser.defaultThresholdPercent)
    }

    @Test("The tag filter ignores case and drops a stale tag")
    func tagFilterIgnoresCaseAndDropsAStaleTag() {
        #expect(shown { $0.tag = .tag("CLIENT") } == ["Caivex", "barter deal"])
        #expect(shown { $0.tag = .untagged } == ["zebra", "Barter"])
        #expect(shown { $0.tag = .tag("gone") }.count == 5)
        let counts = DictionaryBrowser.tagCounts(in: words)
        #expect(counts == [DictionaryTagCount(tag: "Client", count: 2), DictionaryTagCount(tag: "Food", count: 1)])
        #expect(DictionaryBrowser.displayedTagFilter(.tag("CLIENT"), tagCounts: counts) == .tag("Client"))
        #expect(DictionaryBrowser.displayedTagFilter(.tag("gone"), tagCounts: counts) == .all)
        #expect(DictionaryBrowser.displayedTagFilter(.untagged, tagCounts: counts) == .untagged)
    }

    @Test("Filters combine and clearing keeps the sort")
    func filtersCombineAndClearKeepsTheSort() {
        let combined = shown {
            $0.search = "bar"
            $0.replacement = .withReplacement
            $0.threshold = .standard
            $0.tag = .tag("client")
        }
        #expect(combined == ["barter deal"])
        #expect(!DictionaryQuery().isFiltering)
        var query = DictionaryQuery()
        query.sort = .alphabetical
        #expect(!query.isFiltering)
        query.search = " x "
        query.tag = .untagged
        #expect(query.isFiltering)
        query.clearFilters()
        #expect(!query.isFiltering)
        #expect(query.sort == .alphabetical)
    }

    @Test("The count and delete labels read as expected")
    func countAndDeleteLabels() {
        #expect(DictionaryBrowser.countLabel(visible: 5, total: 5) == "5 words")
        #expect(DictionaryBrowser.countLabel(visible: 1, total: 1) == "1 word")
        #expect(DictionaryBrowser.countLabel(visible: 2, total: 5) == "2 of 5 words")
        #expect(DictionaryBrowser.countLabel(visible: 0, total: 0) == "0 words")
        #expect(DictionaryBrowser.deleteTitle(count: 1) == "Delete 1 word?")
        #expect(DictionaryBrowser.deleteTitle(count: 3) == "Delete 3 words?")
    }

    @Test("Selection covers only the shown words")
    func selectionCoversOnlyShownWords() {
        var query = DictionaryQuery()
        query.tag = .tag("client")
        let visible = DictionaryBrowser.visible(words, query: query)
        #expect(DictionaryBrowser.effectiveSelection([id(1), id(2), id(99)], visible: visible) == [id(2)])
        #expect(DictionaryEdits.removing(ids: [id(1), id(5)], from: words).map(\.id) == [id(2), id(3), id(4)])
        #expect(DictionaryEdits.removing(ids: [], from: words) == words)
    }

    @Test("Tag edits reuse the existing spelling")
    func tagEditsReuseTheExistingSpelling() {
        let added = DictionaryEdits.adding(tag: " client ", to: [id(1), id(3)], in: words)
        #expect(added[0].tags == ["Client"])
        #expect(added[0].id == id(1))
        #expect(added[0].addedAt == nil)
        #expect(added[2].tags == ["Food", "Client"])
        #expect(added[2].addedAt == t0.addingTimeInterval(100))
        #expect(added[1] == words[1])
        #expect(added[3] == words[3])
        #expect(DictionaryEdits.adding(tag: "  ", to: [id(1)], in: words) == words)
        #expect(DictionaryEdits.adding(tag: "Client", to: [id(2)], in: words) == words)
        let stripped = DictionaryEdits.removing(tag: "CLIENT", from: [id(2)], in: words)
        #expect(stripped[1].tags.isEmpty)
        #expect(stripped[3].tags == ["client"])
        #expect(DictionaryBrowser.canonicalTag("  food   drink ", existing: ["Food Drink"]) == "Food Drink")
        #expect(DictionaryBrowser.canonicalTag("new", existing: []) == "new")
        #expect(DictionaryBrowser.canonicalTag(" ", existing: ["a"]) == nil)
    }

    @Test("bulk edits persist through the config store")
    func bulkEditsPersistThroughTheConfigStore() throws {
        let (controller, store, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let kept = CustomWord(word: "kept", replacement: "Kept", addedAt: t0, tags: ["Food"])
        let plain = CustomWord(word: "plain", replacement: nil)
        let doomed = CustomWord(word: "doomed", replacement: nil)
        controller.addCustomWord(kept)
        controller.addCustomWord(plain)
        controller.addCustomWord(doomed)
        controller.addTag(" client ", toCustomWords: [kept.id, plain.id])
        controller.removeTag("FOOD", fromCustomWords: [kept.id])
        controller.removeCustomWords(ids: [doomed.id])
        let saved = store.load().customWords
        #expect(saved.first { $0.id == kept.id }?.tags == ["client"])
        #expect(saved.first { $0.id == kept.id }?.addedAt == t0)
        #expect(saved.first { $0.id == plain.id }?.tags == ["client"])
        #expect(saved.first { $0.id == plain.id }?.addedAt == nil)
        #expect(!saved.contains { $0.id == doomed.id })
        #expect(controller.appState.config.customWords == controller.config.customWords)
    }

    @Test("an accepted suggestion gets an added date")
    func acceptedSuggestionGetsAnAddedDate() throws {
        let (controller, _, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let suggestion = DictionarySuggestion(observed: "kvex", replacement: "Caivex")
        controller.updateConfig { $0.dictionarySuggestions = [suggestion] }
        let before = Date()
        controller.acceptDictionarySuggestion(id: suggestion.id)
        let added = try #require(controller.config.customWords.first { $0.word == "kvex" })
        let stamp = try #require(added.addedAt)
        #expect(stamp.timeIntervalSince(before) > -1)
        #expect(stamp.timeIntervalSince(before) < 60)
        #expect(controller.config.dictionarySuggestions.isEmpty)
    }
}
