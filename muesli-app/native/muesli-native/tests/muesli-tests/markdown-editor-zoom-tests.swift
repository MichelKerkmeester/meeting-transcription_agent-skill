// ───────────────────────────────────────────────────────────────
// MODULE: Markdown Editor Zoom Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MuesliNativeApp

// Each test hands the editor coordinator an explicit scale, so the process-wide zoom never changes.

@Suite("Markdown editor zoom")
@MainActor
struct MarkdownEditorZoomTests {
    /// Gives the editor's window an undo manager the test controls. Event grouping is off, so the
    /// test opens and closes each group itself without a running event loop.
    private final class UndoHost: NSObject, NSWindowDelegate {
        let manager: UndoManager = {
            let manager = UndoManager()
            manager.groupsByEvent = false
            return manager
        }()

        func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { manager }
    }

    private struct Editor {
        let coordinator: MarkdownRichTextEditor.Coordinator
        let textView: NSTextView
        let window: NSWindow
        let undoHost: UndoHost
    }

    private static let source = """
    # Launch plan
    Ship the **beta** on Friday.
    - Draft the release note
    - [ ] Check the import
    """

    private func makeEditor(binding: Binding<String>) -> Editor {
        _ = NSApplication.shared
        let coordinator = MarkdownRichTextEditor.Coordinator(text: binding, command: .constant(nil), onTextChange: nil)
        let undoHost = UndoHost()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = undoHost
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        textView.isRichText = true
        textView.allowsUndo = true
        window.contentView = textView
        coordinator.apply(markdown: Self.source, to: textView)
        return Editor(coordinator: coordinator, textView: textView, window: window, undoHost: undoHost)
    }

    private func pointSize(_ textView: NSTextView, at location: Int) -> CGFloat {
        (textView.textStorage?.attribute(.font, at: location, effectiveRange: nil) as? NSFont)?.pointSize ?? 0
    }

    @Test("rescaling 1, 2, 0.67 and back to 1 keeps the markdown, the headings, the selection and the undo stack")
    func rescaleRoundTrip() throws {
        var bound = Self.source
        let editor = makeEditor(binding: Binding(get: { bound }, set: { bound = $0 }))
        let textView = editor.textView
        let coordinator = editor.coordinator
        let undo = editor.undoHost.manager
        defer { editor.window.contentView = nil; editor.window.close() }
        #expect(coordinator.serializedMarkdown(from: textView) == Self.source)

        // One typed edit, so the undo stack holds exactly one user action.
        let shown = textView.string
        let end = (shown as NSString).length
        undo.beginUndoGrouping()
        textView.setSelectedRange(NSRange(location: end, length: 0))
        textView.insertText(" today", replacementRange: NSRange(location: end, length: 0))
        undo.endUndoGrouping()
        let edited = coordinator.serializedMarkdown(from: textView)
        #expect(edited == Self.source + " today")
        #expect(undo.canUndo)

        let typedString = textView.string
        let selection = NSRange(location: 2, length: 6)
        textView.setSelectedRange(selection)
        let bodyLocation = (typedString as NSString).range(of: "Ship").location
        let boldLocation = (typedString as NSString).range(of: "beta").location

        for scale in [2, 0.67, 1] as [CGFloat] {
            coordinator.applyZoom(scale, to: textView)
            #expect(coordinator.scale == scale)
            #expect(coordinator.serializedMarkdown(from: textView) == edited, "the markdown changed at \(scale)")
            #expect(textView.string == typedString)
            #expect(textView.selectedRange() == selection)
            #expect(abs(pointSize(textView, at: 0) - 26 * scale) < 0.01, "the heading lost its size at \(scale)")
            #expect(abs(pointSize(textView, at: bodyLocation) - 16 * scale) < 0.01)
            #expect(abs(pointSize(textView, at: boldLocation) - 16 * scale) < 0.01)
            #expect(textView.textContainerInset == NSSize(width: 34 * scale, height: 30 * scale))
            #expect(undo.canUndo)
            // A zoom is presentation only: it never publishes the binding.
            #expect(bound == Self.source)
        }

        // The typed edit is still the top undo action and nothing else is under it, so no zoom step
        // registered an undo action.
        undo.undo()
        #expect(textView.string == shown)
        #expect(coordinator.serializedMarkdown(from: textView) == Self.source)
        #expect(!undo.canUndo)
    }

    @Test("a zoom during an input method composition waits until the composition ends")
    func rescaleWaitsForComposition() {
        var bound = Self.source
        let editor = makeEditor(binding: Binding(get: { bound }, set: { bound = $0 }))
        let textView = editor.textView
        let coordinator = editor.coordinator
        defer { editor.window.contentView = nil; editor.window.close() }
        // Undo is not under test here, and the test's manager accepts actions only inside a group.
        textView.allowsUndo = false

        let end = (textView.string as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))
        textView.setMarkedText("ka", selectedRange: NSRange(location: 2, length: 0),
                               replacementRange: NSRange(location: end, length: 0))
        #expect(textView.hasMarkedText())

        coordinator.applyZoom(2, to: textView)
        #expect(coordinator.scale == 1)
        #expect(abs(pointSize(textView, at: 0) - 26) < 0.01)
        #expect(textView.hasMarkedText())

        textView.unmarkText()
        coordinator.textViewDidChangeSelection(Notification(name: NSTextView.didChangeSelectionNotification, object: textView))
        #expect(coordinator.scale == 2)
        #expect(abs(pointSize(textView, at: 0) - 52) < 0.01)
        #expect(coordinator.serializedMarkdown(from: textView) == Self.source + "ka")
    }

    @Test("a composition that ends with a text change applies the zoom that waited")
    func pendingZoomAppliesAfterATextChange() {
        var bound = Self.source
        let editor = makeEditor(binding: Binding(get: { bound }, set: { bound = $0 }))
        let textView = editor.textView
        let coordinator = editor.coordinator
        defer { editor.window.contentView = nil; editor.window.close() }
        textView.allowsUndo = false
        let end = (textView.string as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))
        textView.setMarkedText("ka", selectedRange: NSRange(location: 2, length: 0),
                               replacementRange: NSRange(location: end, length: 0))
        coordinator.applyZoom(2, to: textView)
        #expect(coordinator.scale == 1)
        textView.unmarkText()
        coordinator.textDidChange(Notification(name: NSText.didChangeNotification, object: textView))
        #expect(coordinator.scale == 2)
    }

    @Test("the hosted editor follows the zoom its parent hands down")
    func hostedEditorFollowsTheParentZoom() throws {
        _ = NSApplication.shared
        func editor(_ zoom: CGFloat) -> MarkdownRichTextEditor {
            MarkdownRichTextEditor(text: .constant(Self.source), command: .constant(nil), onTextChange: nil, zoom: zoom)
        }
        let host = NSHostingView(rootView: editor(1))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        defer { window.contentView = nil }
        host.layoutSubtreeIfNeeded()
        func findTextView(_ view: NSView) -> NSTextView? {
            if let found = view as? NSTextView { return found }
            for sub in view.subviews { if let found = findTextView(sub) { return found } }
            return nil
        }
        let textView = try #require(findTextView(host))
        let body = (textView.string as NSString).range(of: "Ship").location
        #expect(abs(pointSize(textView, at: body) - 16) < 0.01)

        host.rootView = editor(2)
        host.layoutSubtreeIfNeeded()
        #expect(abs(pointSize(textView, at: body) - 32) < 0.01, "the editor kept its old size")
        #expect(textView.textContainerInset == NSSize(width: 68, height: 60))

        host.rootView = editor(1)
        host.layoutSubtreeIfNeeded()
        #expect(abs(pointSize(textView, at: body) - 16) < 0.01)
    }
}
