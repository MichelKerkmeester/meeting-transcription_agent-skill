// ───────────────────────────────────────────────────────────────
// MODULE: Transcript Speaker Row Tests
// ───────────────────────────────────────────────────────────────
import Testing
@testable import MuesliNativeApp

@Suite("Transcript speaker rows")
struct TranscriptSpeakerRowTests {
    @Test("the first message opens a speaker turn")
    func firstMessageOpensTurn() {
        let messages = TranscriptChatMessage.messages(from: "[10:00:00] Speaker 1: Hello.")

        #expect(TranscriptChatMessage.startsSpeakerTurn(at: 0, in: messages))
    }

    @Test("a change of speaker opens a new turn")
    func speakerChangeOpensTurn() {
        let messages = TranscriptChatMessage.messages(from: """
        [10:00:00] Speaker 1: Hello.
        [10:00:04] Speaker 2: Hi back.
        """)

        #expect(TranscriptChatMessage.startsSpeakerTurn(at: 1, in: messages))
    }

    @Test("back to back lines from one speaker stay in one turn")
    func sameSpeakerContinuesTurn() {
        let messages = TranscriptChatMessage.messages(from: """
        [10:00:00] Speaker 1: Hello.
        [10:00:04] Speaker 1: One more thing.
        """)

        #expect(!TranscriptChatMessage.startsSpeakerTurn(at: 1, in: messages))
    }

    @Test("unnamed lines after unnamed lines stay in one turn")
    func unnamedContinuationStaysInTurn() {
        let messages = TranscriptChatMessage.messages(from: """
        a line with no speaker
        another line with no speaker
        """)

        #expect(messages.allSatisfy { $0.speaker == nil })
        #expect(!TranscriptChatMessage.startsSpeakerTurn(at: 1, in: messages))
    }

    @Test("an unnamed line after a named speaker opens a new turn")
    func unnamedLineAfterNamedSpeakerOpensTurn() {
        let messages = TranscriptChatMessage.messages(from: """
        [10:00:00] Speaker 1: Hello.
        a line with no speaker
        """)

        #expect(messages[1].speaker == nil)
        #expect(TranscriptChatMessage.startsSpeakerTurn(at: 1, in: messages))
    }
}
