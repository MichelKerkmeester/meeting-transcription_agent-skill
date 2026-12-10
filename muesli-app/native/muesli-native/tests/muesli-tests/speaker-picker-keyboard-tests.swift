// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Picker Keyboard Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import SwiftUI
import Testing
@testable import MuesliNativeApp

/// The picker's search field drives the list from the keyboard. These tests drive the real field
/// delegate and the real view over a synthetic store, because the pure helpers alone cannot show
/// that the keys reach them.
@MainActor
@Suite("Speaker picker keyboard", .serialized)
struct SpeakerPickerKeyboardTests {
    private final class Calls {
        var moves: [Int] = []
        var submits = 0
        var escapes = 0
    }

    private func coordinator(_ calls: Calls) -> SpeakerPickerSearchField.Coordinator {
        let field = SpeakerPickerSearchField(
            text: .constant(""),
            onMove: { calls.moves.append($0) },
            onSubmit: { calls.submits += 1 },
            onEscape: { calls.escapes += 1 }
        )
        return SpeakerPickerSearchField.Coordinator(field)
    }

    private func press(_ selector: Selector, in coordinator: SpeakerPickerSearchField.Coordinator, textView: NSTextView = NSTextView()) -> Bool {
        coordinator.control(NSTextField(), textView: textView, doCommandBy: selector)
    }

    @Test("Down and Up move the highlight one row, Return submits and Escape cancels")
    func keysMapToListActions() {
        let calls = Calls()
        let coordinator = coordinator(calls)
        #expect(press(#selector(NSResponder.moveDown(_:)), in: coordinator))
        #expect(press(#selector(NSResponder.moveUp(_:)), in: coordinator))
        #expect(calls.moves == [1, -1])
        #expect(press(#selector(NSResponder.insertNewline(_:)), in: coordinator))
        #expect(calls.submits == 1)
        #expect(press(#selector(NSResponder.cancelOperation(_:)), in: coordinator))
        #expect(calls.escapes == 1)
        // Any other command stays with the text field.
        #expect(!press(#selector(NSResponder.moveLeft(_:)), in: coordinator))
        #expect(calls.moves == [1, -1] && calls.submits == 1 && calls.escapes == 1)
    }

    @Test("keys during an input method composition stay with the input method")
    func compositionKeepsTheKeys() {
        let calls = Calls()
        let coordinator = coordinator(calls)
        _ = NSApplication.shared
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
        let window = NSWindow(contentRect: textView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = textView
        defer { window.contentView = nil }
        textView.setMarkedText("ka", selectedRange: NSRange(location: 2, length: 0), replacementRange: NSRange(location: 0, length: 0))
        #expect(textView.hasMarkedText())
        for selector in [#selector(NSResponder.moveDown(_:)), #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.cancelOperation(_:))] {
            #expect(!press(selector, in: coordinator, textView: textView))
        }
        #expect(calls.moves.isEmpty && calls.submits == 0 && calls.escapes == 0)
    }

    @Test("a highlighted person who is not in the rows is never picked")
    func returnIgnoresAHighlightOutsideTheRows() {
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "gone", ids: ["a"], loadedQuery: "", query: "") == nil)
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "a", ids: ["a"], loadedQuery: "", query: "") == "a")
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for sub in view.subviews { if let found = find(type, in: sub) { return found } }
        return nil
    }

    @Test("Return picks the match for the text in the field only once the rows for that text have landed")
    func returnWaitsForTheRowsOfTheTypedText() async throws {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-picker-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("muesli.db")
        let store = DictationStore(databaseURL: databaseURL)
        try store.migrateIfNeeded()
        let start = Date(timeIntervalSince1970: 1_774_000_000)
        let meetingID = try store.insertMeeting(
            title: "Synthetic picker meeting", calendarEventID: nil, startTime: start,
            endTime: start.addingTimeInterval(80), rawTranscript: "", formattedNotes: "",
            micAudioPath: nil, systemAudioPath: nil, savedRecordingPath: nil
        )
        for (identifier, name) in [("synthetic-1", "Mira Quillet"), ("synthetic-2", "Anna Brennix"), ("synthetic-3", "Zed Telodo")] {
            try store.attachMeetingParticipant(
                meetingID: meetingID,
                participant: MeetingParticipantDraft(participantIdentifier: identifier, displayName: name, emailAddress: nil)
            )
        }
        let mira = try #require(try store.searchMeetingPeople(query: "Mira").first?.personID)

        var chosen: [String] = []
        let view = MeetingSpeakerAssignmentView(
            label: "Speaker 1", currentPersonID: nil, databaseURL: databaseURL,
            onChoose: { chosen.append($0) }, onCancel: {}
        )
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 420), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }
        host.layoutSubtreeIfNeeded()
        let field = try #require(find(NSTextField.self, in: host))
        let coordinator = try #require(field.delegate as? SpeakerPickerSearchField.Coordinator)
        func pressReturn() { _ = coordinator.control(field, textView: NSTextView(), doCommandBy: #selector(NSResponder.insertNewline(_:))) }
        func waitUntilReturnPicks() async -> Bool {
            for _ in 0..<160 {
                pressReturn()
                if !chosen.isEmpty { return true }
                try? await Task.sleep(for: .milliseconds(50))
            }
            return false
        }

        // The first read, for an empty search, must reach the highlight: Return then picks a row.
        #expect(await waitUntilReturnPicks())
        chosen.removeAll()

        // Typing replaces the text at once, but its rows arrive after the pause. Return must wait.
        field.stringValue = "Mira"
        coordinator.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        pressReturn()
        #expect(chosen.isEmpty, "Return picked from rows that answer the earlier text")

        #expect(await waitUntilReturnPicks())
        #expect(chosen == [mira])
    }
}
