// ───────────────────────────────────────────────────────────────
// MODULE: Sidebar Layout Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import Testing
@testable import MuesliNativeApp

// MARK: - 1. SECTIONS
@Suite("Sidebar sections")
struct SidebarSectionTests {
    @Test("Every destination sits under Library or Capture once, Chat and the footer under App")
    func grouping() {
        let sections = SidebarOrder.sections(from: "")
        #expect(sections.map(\.section) == [.library, .capture])
        #expect(sections[0].tabs == [.meetings, .people, .dictionary])
        #expect(sections[1].tabs == [.timeline, .timeTurner, .dictations, .vidshots])
        #expect(SidebarOrder.footer == [.meetingChat, .models, .shortcuts, .settings, .about])
        #expect(Set(SidebarOrder.displayOrder(from: "")) == Set(SidebarOrder.defaults).subtracting([.meetingChat]))
        #expect(SidebarOrder.footer.allSatisfy { SidebarSection.of($0) == .app })
        #expect(SidebarSection.allCases.map(\.title) == ["Library", "Capture", "App"])
    }

    @Test("A saved order keeps its order inside each section")
    func savedOrderWithinSections() {
        let saved = "dictionary,vidshots,meetings,timeline,people"
        let sections = SidebarOrder.sections(from: saved)
        #expect(sections[0].tabs.prefix(3) == [.dictionary, .meetings, .people])
        #expect(sections[1].tabs.prefix(2) == [.vidshots, .timeline])
    }

    @Test("A drag lands only in its own section; a Move up keeps the row in its section")
    func dropsStayInSection() {
        #expect(SidebarOrder.acceptsDrop(of: .dictionary, onto: .meetings))
        #expect(!SidebarOrder.acceptsDrop(of: .dictionary, onto: .timeline))
        #expect(SidebarOrder.acceptsDrop(of: nil, onto: .timeline))
        let up = SidebarOrder.neighbors(of: .dictionary, in: "").above
        #expect(up == .people)
        let moved = SidebarOrder.moving(.dictionary, to: .people, in: "")
        #expect(SidebarOrder.sections(from: moved)[0].tabs == [.meetings, .dictionary, .people])
        #expect(SidebarOrder.sections(from: moved)[1].tabs == SidebarOrder.sections(from: "")[1].tabs)
    }

    @Test("Move up and Move down see the neighbours of the same section only")
    func neighbours() {
        let first = SidebarOrder.neighbors(of: .timeline, in: "")
        #expect(first.above == nil && first.below == .timeTurner)
        let last = SidebarOrder.neighbors(of: .dictionary, in: "")
        #expect(last.above == .people && last.below == nil)
        let footer = SidebarOrder.neighbors(of: .settings, in: "")
        #expect(footer.above == nil && footer.below == nil)
    }
}

// MARK: - 2. SHORTCUTS AND ACCESSORIES
@Suite("Sidebar shortcuts")
@MainActor
struct SidebarShortcutTests {
    @Test("Command-1 to Command-9 each open one destination, as the View menu binds them")
    func viewMenuBindsEveryHint() throws {
        let destinations = SidebarShortcuts.destinations
        #expect(destinations.map { $0.shortcut.label } == (1...9).map { "⌘\($0)" })
        #expect(Set(destinations.map { $0.tab.rawValue }).count == destinations.count)
        #expect(SidebarShortcuts.shortcut(for: .dictations)?.label == "⌘1")
        #expect(SidebarShortcuts.shortcut(for: .meetings)?.label == "⌘2")

        let mainMenu = AppDelegate().standardMenus().mainMenu
        let viewMenu = try #require(mainMenu.item(withTitle: "View")?.submenu)
        for (tab, shortcut) in destinations {
            let item = try #require(viewMenu.item(withTitle: tab.sidebarLabel), "no View item for \(tab)")
            guard case .character(let key) = shortcut.key else { Issue.record("not a character key"); continue }
            #expect(item.keyEquivalent == key)
            #expect(item.keyEquivalentModifierMask == [.command])
            #expect(shortcut.isOwned(by: mainMenu))
            if tab != .dictations && tab != .meetings {
                #expect(item.action == #selector(AppDelegate.showSidebarDestination(_:)))
                #expect(item.representedObject as? String == tab.rawValue)
            }
        }
        #expect(SidebarShortcuts.search.isOwned(by: mainMenu))
    }

    @Test("A destination without a key has none, and its tooltip is its name")
    func noKey() {
        #expect(SidebarShortcuts.shortcut(for: .settings) == nil)
        #expect(SidebarShortcuts.help(for: .settings, label: "Settings") == "Settings")
        #expect(SidebarShortcuts.help(for: .timeline, label: "Timeline") == "Timeline (⌘3)")
    }

    @Test("A saved order from before Chat moved to App drops Chat from the saved sections")
    func savedOrderWithChat() {
        let sections = SidebarOrder.sections(from: "timeline,meetingChat,meetings")
        #expect(!sections.flatMap(\.tabs).contains(.meetingChat))
        #expect(sections[0].tabs.first == .meetings)
    }

    @Test("Rows are Raycast's 28 points")
    func rowHeight() {
        #expect(SidebarMetrics.rowHeight == 28)
    }

    @Test("Hover shows the key in place of the count; Dictations counts its dictations")
    func accessories() {
        #expect(SidebarRowAccessory.accessory(for: .dictations, isHovered: false, dictationCount: 312) == .count(312))
        #expect(SidebarRowAccessory.accessory(for: .dictations, isHovered: true, dictationCount: 312)
            == .shortcut(MuesliShortcut("1", .command)))
        #expect(SidebarRowAccessory.accessory(for: .dictations, isHovered: false, dictationCount: 0) == .none)
        #expect(SidebarRowAccessory.accessory(for: .about, isHovered: true, dictationCount: 5) == .none)
        #expect(SidebarRowAccessory.accessory(for: .timeline, isHovered: false, dictationCount: 5) == .none)
        #expect(SidebarRowAccessory.accessory(for: .dictionary, isHovered: false, dictationCount: 0, dictionaryCount: 35) == .count(35))
        #expect(SidebarRowAccessory.accessory(for: .dictionary, isHovered: false, dictationCount: 0, dictionaryCount: 0) == .none)
    }
}
