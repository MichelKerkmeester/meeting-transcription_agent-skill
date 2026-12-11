// ───────────────────────────────────────────────────────────────
// MODULE: Muesli List Keyboard
// ───────────────────────────────────────────────────────────────
// Keyboard selection for list screens: moving a selection, keeping it through a refresh, and
// deciding which key presses a list takes from the window and which it leaves alone.
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI

// MARK: - 2. SELECTION
enum MuesliListSelection {
    /// The item one step up or down. With nothing selected, down picks the first item and up the
    /// last; at either end the selection stays put.
    static func moved<ID: Hashable>(_ current: ID?, in order: [ID], by offset: Int) -> ID? {
        guard !order.isEmpty else { return nil }
        guard let current, let index = order.firstIndex(of: current) else {
            return offset >= 0 ? order.first : order.last
        }
        return order[min(max(index + offset, 0), order.count - 1)]
    }

    /// The selection after the list refreshed. A surviving item stays selected; a removed one
    /// passes the selection to the item that took its place, or the one before it at the end.
    static func reconciled<ID: Hashable>(_ current: ID?, previousOrder: [ID], newOrder: [ID]) -> ID? {
        guard !newOrder.isEmpty else { return nil }
        guard let current else { return newOrder.first }
        if newOrder.contains(current) { return current }
        if let oldIndex = previousOrder.firstIndex(of: current) {
            let survivors = Set(newOrder)
            if let after = previousOrder[(oldIndex + 1)...].first(where: survivors.contains) { return after }
            if let before = previousOrder[..<oldIndex].last(where: survivors.contains) { return before }
        }
        return newOrder.first
    }
}

// MARK: - 3. KEY ROUTING
enum MuesliListCommand: Equatable {
    case moveUp, moveDown, activate, escape
    case shortcut(MuesliShortcut)
}

enum MuesliKeyRouting {
    /// What holds the keyboard when a key is pressed.
    enum Focus: Equatable {
        /// No text input: a button, the list or the window itself.
        case none
        /// A one-line field such as the search field, which keeps typing and editing keys.
        case singleLineField
        /// A multi-line editor such as the chat composer, which keeps every key.
        case multiLineEditor
    }

    /// The list command a key press is, or nil to let the window handle it as it would anyway.
    /// A key the menu bar owns is never taken. A multi-line editor gives up only the shortcuts
    /// in `editorShortcuts`, so a panel can still be closed from inside it.
    static func command(
        for shortcut: MuesliShortcut,
        focus: Focus,
        menuOwnsShortcut: Bool,
        editorShortcuts: Set<MuesliShortcut> = []
    ) -> MuesliListCommand? {
        if menuOwnsShortcut { return nil }
        if focus == .multiLineEditor {
            return editorShortcuts.contains(shortcut) ? .shortcut(shortcut) : nil
        }
        switch (shortcut.key, shortcut.modifiers.isEmpty) {
        case (.upArrow, true): return .moveUp
        case (.downArrow, true): return .moveDown
        case (.returnKey, true): return .activate
        case (.escape, true): return .escape
        case (.delete, _):
            // Delete edits text in a field; the list never takes it.
            return nil
        default:
            break
        }
        let held = shortcut.modifiers.intersection([.command, .control])
        guard !held.isEmpty else { return nil }
        return .shortcut(shortcut)
    }

    @MainActor
    static func focus(of responder: NSResponder?) -> Focus {
        guard let textView = responder as? NSTextView else { return .none }
        return textView.isFieldEditor ? .singleLineField : .multiLineEditor
    }
}

// MARK: - 4. KEY MONITOR
/// Watches key presses in the window that hosts it and hands list commands to `handler`, with
/// what held the keyboard. The handler answers whether it used the command; an unused key goes
/// on to the window unchanged.
/// Sheets, alerts and other windows never reach it.
struct MuesliKeyMonitor: NSViewRepresentable {
    var isActive: Bool
    var editorShortcuts: Set<MuesliShortcut> = []
    var handler: (MuesliListCommand, MuesliKeyRouting.Focus) -> Bool

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        view.configuration = (isActive, editorShortcuts, handler)
        return view
    }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.configuration = (isActive, editorShortcuts, handler)
    }

    static func dismantleNSView(_ view: MonitorView, coordinator: ()) {
        view.removeMonitor()
    }

    final class MonitorView: NSView {
        var configuration: (isActive: Bool, editorShortcuts: Set<MuesliShortcut>, handler: (MuesliListCommand, MuesliKeyRouting.Focus) -> Bool)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                return MainActor.assumeIsolated { self.handle(event) ? nil : event }
            }
        }

        func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        @MainActor
        private func handle(_ event: NSEvent) -> Bool {
            guard let configuration, configuration.isActive,
                  let window, event.window === window, window.attachedSheet == nil,
                  let shortcut = MuesliShortcut(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers,
                                                flags: event.modifierFlags) else { return false }
            let focus = MuesliKeyRouting.focus(of: window.firstResponder)
            let command = MuesliKeyRouting.command(
                for: shortcut,
                focus: focus,
                menuOwnsShortcut: shortcut.isOwned(by: NSApp.mainMenu),
                editorShortcuts: configuration.editorShortcuts
            )
            guard let command else { return false }
            return configuration.handler(command, focus)
        }
    }
}

extension View {
    /// Routes list keys in this view's window to `handler` while `isActive` is true.
    func muesliKeyMonitor(
        isActive: Bool,
        editorShortcuts: Set<MuesliShortcut> = [],
        handler: @escaping (MuesliListCommand, MuesliKeyRouting.Focus) -> Bool
    ) -> some View {
        background(
            MuesliKeyMonitor(isActive: isActive, editorShortcuts: editorShortcuts, handler: handler)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        )
    }
}
