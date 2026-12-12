// ───────────────────────────────────────────────────────────────
// MODULE: Global Search Layout Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

// MARK: - 1. HELPERS
private enum SearchFixture {
    static let utc = TimeZone(identifier: "UTC")!
    static let gb = Locale(identifier: "en_GB")
    static let morning = Date(timeIntervalSince1970: 1_760_003_580)

    static func result(
        _ kind: GlobalSearchKind = .dictation,
        title: String = "Weekly review",
        excerpt: String = "Send the notes",
        app: String = "",
        media: Bool = true
    ) -> GlobalSearchResult {
        GlobalSearchResult(kind: kind, sourceID: "1", date: morning, title: title, excerpt: excerpt,
                           appName: app, bundleID: "", mediaAvailable: media)
    }
}

// MARK: - 2. SCOPE
@Suite("Global search scope menu")
struct GlobalSearchScopeTests {
    @Test("The menu lists All, every kind once and People right after Meetings")
    func optionsOrder() throws {
        let options = GlobalSearchScope.options
        #expect(options.first == .all)
        #expect(options.count == GlobalSearchKind.allCases.count + 2)
        let meetings = try #require(options.firstIndex(of: .kind(.meeting)))
        #expect(options[meetings + 1] == .people)
        #expect(Set(options).count == options.count)
        #expect(options.map(\.label).prefix(4) == ["All", "Dictations", "Meetings", "People"])
    }

    @Test("Choosing a scope sets the request as the chips did and reads back as the same scope")
    func applyingAScope() {
        var request = GlobalSearchRequest(text: "budget", app: "Slack")
        request.person = MeetingParticipantDraft(participantIdentifier: "p", displayName: "A", emailAddress: nil)

        let kind = GlobalSearchScope.kind(.dictation).applied(to: request)
        #expect(kind.kind == .dictation && !kind.showsPeople && kind.person == nil && kind.app == "Slack")
        #expect(GlobalSearchScope(kind) == .kind(.dictation))

        let people = GlobalSearchScope.people.applied(to: request)
        #expect(people.showsPeople && people.kind == .meeting && people.app.isEmpty && people.person == nil)
        #expect(GlobalSearchScope(people) == .people)

        let all = GlobalSearchScope.all.applied(to: people)
        #expect(all.kind == nil && !all.showsPeople)
        #expect(GlobalSearchScope(all) == .all)
        #expect(all.text == "budget")
    }
}

// MARK: - 3. ROWS
@Suite("Global search rows")
struct GlobalSearchRowTests {
    @Test("A result is one line: kind icon, title, flattened excerpt, app and date")
    func resultRow() {
        let row = GlobalSearchRowLogic.row(
            for: SearchFixture.result(excerpt: "Send the notes\nto finance", app: "Mail"),
            locale: SearchFixture.gb, timeZone: SearchFixture.utc)
        #expect(row.icon == .symbol("waveform"))
        #expect(row.title == "Weekly review")
        #expect(row.subtitle == "Send the notes to finance")
        #expect(row.accessories.first == .text("Mail"))
        #expect(row.accessories.count == 2)
        if case .text(let date) = row.accessories.last { #expect(date.contains("2025")) } else { Issue.record("no date") }
    }

    @Test("An untitled result shows its kind, and text-only screen history says so")
    func untitledAndTextOnly() {
        let row = GlobalSearchRowLogic.row(for: SearchFixture.result(.screenHistory, title: "", media: false),
                                           locale: SearchFixture.gb, timeZone: SearchFixture.utc)
        #expect(row.title == "Screen history")
        #expect(row.icon == .symbol("clock.arrow.circlepath"))
        #expect(row.accessories.contains(.tag("Text only", .neutral)))
        #expect(!row.accessories.contains { if case .text(let text) = $0 { return text.isEmpty } else { return false } })
    }

    @Test("The bar counts results, people and the top 100 cap")
    func countLine() {
        #expect(GlobalSearchRowLogic.countLine(count: 1, showsPeopleList: false, hasPerson: false, hasMore: false) == "1 result")
        #expect(GlobalSearchRowLogic.countLine(count: 7, showsPeopleList: false, hasPerson: false, hasMore: false) == "7 results")
        #expect(GlobalSearchRowLogic.countLine(count: 3, showsPeopleList: true, hasPerson: false, hasMore: false) == "3 people")
        #expect(GlobalSearchRowLogic.countLine(count: 100, showsPeopleList: false, hasPerson: false, hasMore: false)
            == "Top 100 results · narrow your search for more")
        #expect(GlobalSearchRowLogic.countLine(count: 100, showsPeopleList: false, hasPerson: true, hasMore: true)
            == "100 meetings · more available")
    }

    @Test("Results group by kind in the order each kind first came back, keeping their order inside")
    func groupedByKind() {
        let results = [
            SearchFixture.result(.meeting, title: "M1"),
            SearchFixture.result(.dictation, title: "D1"),
            SearchFixture.result(.meeting, title: "M2"),
            SearchFixture.result(.recap, title: "R1"),
            SearchFixture.result(.dictation, title: "D2"),
        ]
        #expect(GlobalSearchRowLogic.groupedByKind(results).map(\.title) == ["M1", "M2", "D1", "D2", "R1"])
        #expect(GlobalSearchRowLogic.sections(results).map(\.kind) == [.meeting, .dictation, .recap])
        #expect(GlobalSearchRowLogic.sections([]).isEmpty)
    }
}

// MARK: - 4. ACTIONS AND KEYS
@Suite("Global search actions and keys")
struct GlobalSearchActionTests {
    @Test("Open on Return comes first; a person adds the way back and more meetings")
    func primaryActions() {
        let plain = GlobalSearchActionLogic.primary(.init(hasSelection: true))
        #expect(plain.map(\.id) == [.open])
        #expect(plain.first?.shortcut == .returnKey)
        #expect(plain.first?.isEnabled == true)

        let person = GlobalSearchActionLogic.primary(.init(hasSelection: false, hasPerson: true, hasMore: true))
        #expect(person.map(\.id) == [.open, .backToPeople, .showMore])
        #expect(person.first?.isEnabled == false)

        let people = GlobalSearchActionLogic.primary(.init(hasSelection: true, showsPeopleList: true))
        #expect(people.map(\.id) == [.showMeetings])
    }

    @Test("A preview offers copy and back; a failed refresh cannot copy")
    func previewActions() {
        let items = GlobalSearchActionLogic.primary(.init(isPreviewing: true, canCopyPreview: false))
        #expect(items.map(\.id) == [.copyText, .backToResults])
        #expect(items.first?.isEnabled == false)
    }

    @Test("Scope and date pages check the current choice; the People list has no dates")
    func filterPages() {
        let context = GlobalSearchActionContext(scope: .people, period: .week)
        let scopes = GlobalSearchActionLogic.scopes(context)
        #expect(scopes.count == GlobalSearchScope.options.count)
        #expect(scopes.first { $0.id == .scope(.people) }?.symbol == "checkmark")
        #expect(scopes.filter { $0.symbol == "checkmark" }.count == 1)

        let periods = GlobalSearchActionLogic.periods(context)
        #expect(periods.count == GlobalSearchPeriod.allCases.count)
        #expect(periods.first { $0.id == .period(.week) }?.symbol == "checkmark")
        #expect(GlobalSearchActionLogic.periods(.init(showsPeopleList: true)).isEmpty)
        #expect(GlobalSearchActionLogic.periods(.init(showsPeopleList: true, hasPerson: true)).count == 4)
    }

    @Test("The search field keeps arrows, Return and Escape; Command-K toggles the actions")
    func keys() {
        for command in [MuesliListCommand.moveUp, .moveDown, .activate, .escape] {
            #expect(GlobalSearchKeyLogic.outcome(for: command) == .passThrough)
        }
        #expect(GlobalSearchKeyLogic.outcome(for: .shortcut(GlobalSearchShortcuts.actions)) == .toggleActions)
        let other = MuesliShortcut("e", .command)
        #expect(GlobalSearchKeyLogic.outcome(for: .shortcut(other)) == .action(other))
    }

    @Test("The panel keys are free in the app menu")
    @MainActor func keysAvoidTheMenuBar() {
        let menu = AppDelegate().standardMenus().mainMenu
        for shortcut in GlobalSearchShortcuts.listShortcuts {
            #expect(!shortcut.isOwned(by: menu), "\(shortcut.label) belongs to a menu item")
        }
    }
}
