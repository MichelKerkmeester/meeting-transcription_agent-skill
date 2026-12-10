// ───────────────────────────────────────────────────────────────
// MODULE: AI Bubble Zoom Tests
// ───────────────────────────────────────────────────────────────
import SwiftUI
import Testing
import AIElementsSwift

// The user message bubble is drawn inside a dependency that cannot see the app's zoom, so the
// theme carries the host's size mapping in. A bubble that ignored it would keep design-sized
// padding and corners while the text around it grew, which reads as a cramped box at any zoom
// above actual size.

@MainActor
@Suite("AI bubble zoom")
struct AIBubbleZoomTests {
    private func size(of theme: AIElementsTheme) -> (width: CGFloat, height: CGFloat) {
        let renderer = ImageRenderer(content:
            AIMessage(role: .user) { Text("Hi") }.aiElementsTheme(theme)
        )
        guard let image = renderer.nsImage else { return (.zero, .zero) }
        return (image.size.width, image.size.height)
    }

    @Test("the default theme maps a design size to itself")
    func defaultMetricIsTheIdentity() {
        #expect(AIElementsTheme().metric(14) == 14)
        #expect(AIElementsTheme().metric(10) == 10)
    }

    @Test("doubling the metric adds the doubled padding to the user bubble")
    func doubledMetricGrowsTheBubble() {
        let plain = size(of: AIElementsTheme())
        let doubled = size(of: AIElementsTheme(metric: { $0 * 2 }))

        #expect(plain.width > 0)
        #expect(plain.height > 0)
        #expect(doubled.width >= plain.width + 2 * 14)
        #expect(doubled.height >= plain.height + 2 * 10)
    }
}
