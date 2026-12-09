// ───────────────────────────────────────────────────────────────
// MODULE: People Sidebar Order Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("People sidebar order")
struct PeopleSidebarOrderTests {

    @Test("People is a default sidebar destination between Meetings and Chat")
    func defaultPosition() throws {
        #expect(SidebarOrder.defaults.filter { $0 == .people }.count == 1)
        let people = try #require(SidebarOrder.defaults.firstIndex(of: .people))
        let meetings = try #require(SidebarOrder.defaults.firstIndex(of: .meetings))
        let chat = try #require(SidebarOrder.defaults.firstIndex(of: .meetingChat))
        #expect(people == meetings + 1)
        #expect(chat == people + 1)
        #expect(SidebarOrder.tabs(from: "") == SidebarOrder.defaults)
    }

    @Test("An old saved order gains People once and keeps its own order")
    func oldSavedOrderGainsPeople() {
        let saved = "meetingChat,timeline,timeTurner,dictations,vidshots,meetings,dictionary"
        let restored = SidebarOrder.tabs(from: saved)
        #expect(restored.filter { $0 == .people }.count == 1)
        #expect(restored.last == .people)
        #expect(restored.count == SidebarOrder.defaults.count)
        #expect(SidebarOrder.encode(Array(restored.dropLast())) == saved)
    }

    @Test("A saved order with People keeps its place and ignores duplicates")
    func savedOrderKeepsPeoplePosition() {
        let restored = SidebarOrder.tabs(from: "people,timeline,people,retired")
        #expect(restored.first == .people)
        #expect(restored.filter { $0 == .people }.count == 1)
        #expect(restored.count == SidebarOrder.defaults.count)
        #expect(SidebarOrder.tabs(from: SidebarOrder.encode(restored)) == restored)
    }

    @Test("People can be moved like any other destination")
    func movesAndInserts() {
        let moved = SidebarOrder.moving(.people, to: .timeline, in: "")
        #expect(SidebarOrder.tabs(from: moved).first == .people)
        let inserted = SidebarOrder.inserting(.people, relativeTo: .dictionary, after: true, in: "")
        #expect(SidebarOrder.tabs(from: inserted).last == .people)
    }

    @Test("Every switch over the tabs names People")
    func switchesNamePeople() {
        #expect(DashboardTab(rawValue: "people") == .people)
        #expect(DashboardTab.allCases.contains(.people))
        #expect(DashboardTab.people.sidebarLabel == "People")
        #expect(DashboardTab.people.sidebarIcon == "person.text.rectangle")
        #expect(NewFeature.sidebar(.people) == nil)
        #expect(DashboardTab.people.sidebarFeatureTourTarget == nil)

        // Two destinations must never render the same row name.
        let labels = DashboardTab.allCases.map(\.sidebarLabel)
        #expect(labels.allSatisfy { !$0.isEmpty })
        #expect(Set(labels).count == labels.count)
        #expect(DashboardTab.allCases.allSatisfy { !$0.sidebarIcon.isEmpty })
    }
}
