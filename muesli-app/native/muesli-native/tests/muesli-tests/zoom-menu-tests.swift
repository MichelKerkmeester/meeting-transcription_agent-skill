// ───────────────────────────────────────────────────────────────
// MODULE: Zoom Menu Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import Testing
@testable import MuesliNativeApp

// Each test injects its own zoom model, so the process-wide `MuesliTheme.zoom` never changes here.

@Suite("View menu zoom commands", .serialized)
@MainActor
struct ZoomMenuTests {
    private struct Fixture {
        let delegate: AppDelegate
        let zoom: MuesliZoom
        let mainMenu: NSMenu
        let windowMenu: NSMenu
        let viewMenu: NSMenu
        let defaultsName: String

        func item(_ action: Selector, key: String) throws -> NSMenuItem {
            try #require(viewMenu.items.first { $0.action == action && $0.keyEquivalent == key })
        }

        func tearDown() {
            UserDefaults(suiteName: defaultsName)?.removePersistentDomain(forName: defaultsName)
        }
    }

    private func makeFixture(step: MuesliZoomStep = .percent100) throws -> Fixture {
        _ = NSApplication.shared
        let name = "ZoomMenuTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.set(step.rawValue, forKey: MuesliZoom.preferenceKey)
        let zoom = MuesliZoom(defaults: defaults)
        let delegate = AppDelegate()
        delegate.zoom = zoom
        let menus = delegate.standardMenus()
        let viewMenu = try #require(menus.mainMenu.item(withTitle: "View")?.submenu)
        return Fixture(delegate: delegate, zoom: zoom, mainMenu: menus.mainMenu,
                       windowMenu: menus.windowMenu, viewMenu: viewMenu, defaultsName: name)
    }

    @Test("View menu carries zoom in, its unshifted alternate, zoom out and actual size")
    func viewMenuZoomItems() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }

        let zoomIn = try fixture.item(#selector(AppDelegate.zoomIn(_:)), key: "+")
        #expect(zoomIn.title == "Zoom In")
        #expect(zoomIn.keyEquivalentModifierMask == [.command])
        #expect(!zoomIn.isHidden)
        #expect(zoomIn.target === fixture.delegate)

        let alternate = try fixture.item(#selector(AppDelegate.zoomIn(_:)), key: "=")
        #expect(alternate.keyEquivalentModifierMask == [.command])
        #expect(alternate.isHidden)
        #expect(alternate.allowsKeyEquivalentWhenHidden)
        #expect(alternate.target === fixture.delegate)

        let zoomOut = try fixture.item(#selector(AppDelegate.zoomOut(_:)), key: "-")
        #expect(zoomOut.title == "Zoom Out")
        #expect(zoomOut.keyEquivalentModifierMask == [.command])
        #expect(zoomOut.target === fixture.delegate)

        let actualSize = try fixture.item(#selector(AppDelegate.resetZoom(_:)), key: "0")
        #expect(actualSize.title == "Actual Size")
        #expect(actualSize.keyEquivalentModifierMask == [.command])
        #expect(actualSize.target === fixture.delegate)

        let level = try #require(fixture.viewMenu.item(withTag: AppDelegate.zoomLevelTag))
        #expect(level.title == "Zoom Level: 100%")
        #expect(!level.isEnabled)
        #expect(fixture.viewMenu.delegate === fixture.delegate)
    }

    @Test("existing View and Window items keep their titles and actions")
    func existingItemsUnchanged() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }
        // No zoom item takes the Window menu's "Zoom" title, which resizes the window.
        let windowZoom = try #require(fixture.windowMenu.item(withTitle: "Zoom"))
        #expect(windowZoom.action == #selector(NSWindow.performZoom(_:)))
        #expect(fixture.viewMenu.item(withTitle: "Zoom") == nil)
        #expect(fixture.viewMenu.item(withTitle: "Dictations")?.keyEquivalent == "1")
        #expect(fixture.viewMenu.item(withTitle: "Meetings")?.keyEquivalent == "2")
    }

    @Test("zoom commands disable at the ends of the ladder and actual size disables at 100%",
          arguments: MuesliZoomStep.allCases)
    func validation(step: MuesliZoomStep) throws {
        let fixture = try makeFixture(step: step)
        defer { fixture.tearDown() }
        let zoomIn = try fixture.item(#selector(AppDelegate.zoomIn(_:)), key: "+")
        let alternate = try fixture.item(#selector(AppDelegate.zoomIn(_:)), key: "=")
        let zoomOut = try fixture.item(#selector(AppDelegate.zoomOut(_:)), key: "-")
        let actualSize = try fixture.item(#selector(AppDelegate.resetZoom(_:)), key: "0")

        #expect(fixture.delegate.validateMenuItem(zoomIn) == (step != .percent200))
        #expect(fixture.delegate.validateMenuItem(alternate) == (step != .percent200))
        #expect(fixture.delegate.validateMenuItem(zoomOut) == (step != .percent67))
        #expect(fixture.delegate.validateMenuItem(actualSize) == (step != .percent100))
    }

    @Test("the level item shows the current step when the menu opens")
    func levelTitleRefreshes() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }
        fixture.zoom.set(.percent125)
        fixture.delegate.menuNeedsUpdate(fixture.viewMenu)
        #expect(fixture.viewMenu.item(withTag: AppDelegate.zoomLevelTag)?.title == "Zoom Level: 125%")
        #expect(AppDelegate.zoomLevelTitle(.percent67) == "Zoom Level: 67%")
    }

    @Test("actions without a controller change only the injected zoom")
    func actionsChangeOnlyInjectedZoom() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }
        let global = MuesliTheme.zoom.step

        fixture.delegate.zoomIn(nil)
        #expect(fixture.zoom.step == .percent110)
        fixture.delegate.zoomIn(nil)
        #expect(fixture.zoom.step == .percent125)
        fixture.delegate.zoomOut(nil)
        #expect(fixture.zoom.step == .percent110)
        fixture.delegate.resetZoom(nil)
        #expect(fixture.zoom.step == .percent100)
        fixture.delegate.zoomOut(nil)
        #expect(fixture.zoom.step == .percent90)
        #expect(MuesliTheme.zoom.step == global)
    }

    /// A recording lives in the controller and its capture sessions. The test above shows the
    /// actions change only the zoom model; this one shows the window step, the only other effect of
    /// the path, changes only the window's minimum and frame and keeps its content.
    @Test("the zoom path changes only the zoom model and the window minimum")
    func zoomPathTouchesOnlyZoomAndWindowMinimum() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }
        let global = MuesliTheme.zoom.step
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 600, height: 620),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 620))
        let field = NSTextField(string: "draft")
        content.addSubview(field)
        window.contentView = content
        #expect(window.makeFirstResponder(field))
        let responder = window.firstResponder
        let base = DashboardWindowLayout.baseContentSize

        while fixture.zoom.canZoomIn { fixture.delegate.zoomIn(nil) }
        #expect(fixture.zoom.step == .percent200)
        window.applyZoomedContentMinimum(base: base, factor: fixture.zoom.factor)
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame.size
        let minimum = MuesliZoomWindowSizing.contentSize(base: base, factor: 2, visible: visible)
        #expect(window.contentMinSize == minimum)
        let grownContent = window.contentRect(forFrameRect: window.frame).size
        #expect(grownContent.width >= minimum.width && grownContent.height >= minimum.height)
        #expect(window.contentView === content)
        #expect(window.firstResponder === responder)
        #expect(field.stringValue == "draft")

        let grownFrame = window.frame
        fixture.delegate.resetZoom(nil)
        window.applyZoomedContentMinimum(base: base, factor: fixture.zoom.factor)
        #expect(window.contentMinSize == base)
        #expect(window.frame == grownFrame)
        #expect(window.contentView === content)
        #expect(MuesliTheme.zoom.step == global)
    }

    @Test("Command = and Command Shift = reach zoom in through AppKit key matching")
    func keyEquivalentsReachZoomIn() throws {
        let fixture = try makeFixture()
        defer { fixture.tearDown() }
        let plain = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command], timestamp: 0,
            windowNumber: 0, context: nil, characters: "=", charactersIgnoringModifiers: "=",
            isARepeat: false, keyCode: 24
        ))
        #expect(fixture.viewMenu.performKeyEquivalent(with: plain))
        #expect(fixture.zoom.step == .percent110)

        let shifted = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command, .shift], timestamp: 0,
            windowNumber: 0, context: nil, characters: "+", charactersIgnoringModifiers: "+",
            isARepeat: false, keyCode: 24
        ))
        #expect(fixture.viewMenu.performKeyEquivalent(with: shifted))
        #expect(fixture.zoom.step == .percent125)

        let minus = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.command], timestamp: 0,
            windowNumber: 0, context: nil, characters: "-", charactersIgnoringModifiers: "-",
            isARepeat: false, keyCode: 27
        ))
        #expect(fixture.viewMenu.performKeyEquivalent(with: minus))
        #expect(fixture.zoom.step == .percent110)
    }
}
