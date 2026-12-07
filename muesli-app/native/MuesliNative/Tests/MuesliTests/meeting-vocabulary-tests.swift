// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Vocabulary Tests
// ───────────────────────────────────────────────────────────────
import Testing
import Foundation
import MuesliCore
@testable import MuesliNativeApp

private actor HintTrace {
    private(set) var seen: [String: [String]] = [:]
    func record(_ name: String, _ terms: [String]) { seen[name] = terms }
}

@Suite("Meeting vocabulary")
struct MeetingVocabularyTests {

    let caivex = [CustomWord(word: "Caivex", replacement: "Caivex")]
    let labels = [
        CustomWord(word: "Speaker", replacement: "Spreker"),
        CustomWord(word: "You", replacement: "Jij"),
    ]

    @Test("line break and timestamp survive line end match")
    func lineBreakAndTimestampSurviveLineEndMatch() {
        let text = "[10:00:05] Speaker 1: we talked to caivex\n[10:00:09] You: yes"
        let result = MeetingVocabulary.apply(to: text, customWords: caivex)
        #expect(result == MeetingVocabulary.Replacement(
            text: "[10:00:05] Speaker 1: we talked to Caivex\n[10:00:09] You: yes",
            changedLineCount: 1
        ))
    }

    @Test("speaker label is never replaced")
    func speakerLabelIsNeverReplaced() {
        let text = "[10:00:05] Speaker 1: the speaker said you\n[10:00:09] You: fine"
        let result = MeetingVocabulary.apply(to: text, customWords: labels)
        #expect(result.text == "[10:00:05] Speaker 1: the Spreker said Jij\n[10:00:09] You: fine")
        #expect(result.changedLineCount == 1)

        for (line, body) in [
            ("[10:00:05] Local speaker 2: hi", "hi"),
            ("[10:00] Others: hi", "hi"),
            ("[10:00:05] Multiple speakers: hi", "hi"),
            ("[10:00:05] Unknown speaker: x", "x"),
        ] {
            let split = MeetingVocabulary.splitSpeakerPrefix(Substring(line))
            #expect(String(split.body) == body)
        }

        let plain = MeetingVocabulary.splitSpeakerPrefix(Substring("plain you text"))
        #expect(plain.prefix.isEmpty)
    }

    @Test("phrase across consolidated segments matches")
    func phraseAcrossConsolidatedSegmentsMatches() {
        let merged = TranscriptFormatter.merge(
            micSegments: [],
            systemSegments: [
                SpeechSegment(start: 0, end: 1, text: "we use muesli"),
                SpeechSegment(start: 1.5, end: 2.5, text: "native every day"),
            ],
            meetingStart: Date(timeIntervalSince1970: 0)
        )
        #expect(merged.components(separatedBy: "\n").count == 1)

        let phrase = [CustomWord(word: "muesli native", replacement: "Muesli Native")]
        let replaced = MeetingVocabulary.apply(to: merged, customWords: phrase)
        #expect(replaced.text.hasSuffix("Others: we use Muesli Native every day"))
        #expect(replaced.changedLineCount == 1)

        #expect(MeetingVocabulary.apply(to: "we use muesli", customWords: phrase).changedLineCount == 0)
        #expect(MeetingVocabulary.apply(to: "native every day", customWords: phrase).changedLineCount == 0)
    }

    @Test("plain text without prefix is replaced")
    func plainTextWithoutPrefixIsReplaced() async {
        let expected = MeetingVocabulary.Replacement(text: "we talked to Caivex", changedLineCount: 1)
        #expect(MeetingVocabulary.apply(to: "we talked to caivex", customWords: caivex) == expected)
        #expect(await MeetingVocabulary.applyOffMain(to: "we talked to caivex", customWords: caivex) == expected)
    }

    @Test("no match leaves text byte identical")
    func noMatchLeavesTextByteIdentical() {
        let text = "[10:00:05] You: a  b \n\n[10:00:09] Others: c\n"
        let unchanged = MeetingVocabulary.apply(to: text, customWords: caivex)
        #expect(unchanged.text == text)
        #expect(Array(unchanged.text.utf8) == Array(text.utf8))
        #expect(unchanged.changedLineCount == 0)

        let prefixed = "[10:00:05] Speaker 1: we talked to caivex\n[10:00:09] You: yes"
        let untouched = MeetingVocabulary.apply(to: prefixed, customWords: [])
        #expect(untouched.text == prefixed)
        #expect(untouched.changedLineCount == 0)

        let empty = MeetingVocabulary.apply(to: "", customWords: caivex)
        #expect(empty.text.isEmpty)
        #expect(empty.changedLineCount == 0)
    }

    @Test("entry threshold decides fuzzy matches")
    func entryThresholdDecidesFuzzyMatches() {
        let text = "[10:00:05] You: talk to Kvex tomorrow"

        let permissive = [CustomWord(
            word: "Caivex",
            replacement: "Caivex",
            matchingThreshold: CustomWord.thresholdRange.lowerBound
        )]
        #expect(MeetingVocabulary.apply(to: text, customWords: permissive).text == "[10:00:05] You: talk to Caivex tomorrow")

        let strict = [CustomWord(
            word: "Caivex",
            replacement: "Caivex",
            matchingThreshold: CustomWord.thresholdRange.upperBound
        )]
        #expect(MeetingVocabulary.apply(to: text, customWords: strict).changedLineCount == 0)
    }

    @Test("split word is not joined")
    func splitWordIsNotJoined() {
        let text = "[10:00:05] You: we use mues li daily"
        let entry = [CustomWord(
            word: "muesli",
            replacement: "Muesli",
            matchingThreshold: CustomWord.thresholdRange.upperBound
        )]
        let result = MeetingVocabulary.apply(to: text, customWords: entry)
        #expect(result.text == text)
        #expect(result.changedLineCount == 0)
    }

    @Test("live line keeps label and replaces text")
    func liveLineKeepsLabelAndReplacesText() {
        let line = MeetingVocabulary.liveLine(
            timestampLabel: "10:00:05",
            speaker: "You",
            text: "you said caivex",
            customWords: labels + caivex
        )
        #expect(line == "[10:00:05] You: Jij said Caivex")
    }

    @Test("hint terms use target spelling once in order")
    func hintTermsUseTargetSpellingOnceInOrder() {
        let entries = [
            CustomWord(word: "caivecks", replacement: "Caivex"),
            CustomWord(word: "Caivex", replacement: nil),
            CustomWord(word: " ", replacement: nil),
            CustomWord(word: "muesli", replacement: " Muesli "),
        ]
        #expect(MeetingVocabulary.hintTerms(from: entries) == ["Caivex", "Muesli"])

        let deleting = [
            CustomWord(word: "um", replacement: ""),
            CustomWord(word: "muesli", replacement: nil),
        ]
        #expect(MeetingVocabulary.hintTerms(from: deleting) == ["muesli"])

        let many = (0..<300).map { CustomWord(word: "w\($0)", replacement: nil) }
        #expect(MeetingVocabulary.hintTerms(from: many).count == 256)
    }

    @Test("prompt tokens keep whole terms within budget")
    func promptTokensKeepWholeTermsWithinBudget() {
        let encode = { (text: String) in [50258] + text.unicodeScalars.map { Int($0.value) } + [50257] }
        let terms = ["ab", "cdefg", "hi"]

        #expect(MeetingVocabulary.promptTokens(
            for: terms,
            specialTokenBegin: 50257,
            budget: 6,
            encode: encode
        ) == [32, 97, 98, 32, 104, 105])

        #expect(MeetingVocabulary.promptTokens(
            for: terms,
            specialTokenBegin: 50257,
            budget: 0,
            encode: encode
        ).isEmpty)

        #expect(MeetingVocabulary.promptTokens(
            for: terms,
            specialTokenBegin: 50257,
            encode: encode
        ).count == 12)

        let pairs = (0..<40).map { _ in "ab" }
        #expect(MeetingVocabulary.promptTokens(for: pairs, specialTokenBegin: 50257, encode: encode).count == 30)
        let singles = (0..<40).map { _ in "a" }
        #expect(MeetingVocabulary.promptTokens(for: singles, specialTokenBegin: 50257, encode: encode).count == 32)
    }

    @Test("meeting routes carry the hint and dictation does not")
    func meetingChunksCarryTheHintAndDictationDoesNot() async throws {
        let coordinator = TranscriptionCoordinator(), trace = HintTrace()
        await coordinator.testingInstallASR(prepare: { _ in }, infer: { _, url in
            await trace.record(url.lastPathComponent, MeetingVocabulary.activeHintTerms)
            return .init(text: "ok", segments: [])
        })
        await coordinator.setMeetingVocabularyTerms(["Caivex"])
        _ = try await coordinator.transcribeMeetingChunk(at: URL(fileURLWithPath: "/chunk.wav"), backend: .whisperSmall)
        _ = try await coordinator.transcribeMeeting(at: URL(fileURLWithPath: "/meeting.wav"), backend: .whisperSmall)
        _ = try await coordinator.transcribeDictation(at: URL(fileURLWithPath: "/dictation.wav"), backend: .whisperSmall)
        let seen = await trace.seen
        #expect(seen["chunk.wav"] == ["Caivex"])
        #expect(seen["meeting.wav"] == ["Caivex"])
        #expect(seen["dictation.wav"] == [])
    }
}
