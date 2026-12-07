// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Vocabulary Corpus Tests
// ───────────────────────────────────────────────────────────────
import Testing
import Foundation
import MuesliCore
@testable import MuesliNativeApp

// The corpus drives the three doors the app uses for dictionary corrections: a saved
// transcript goes through `apply`, a live caption goes through `liveLine`, and a run
// of caption segments is rendered both ways so the live and the saved spelling of the
// same words stay visible next to each other.
//
// Every row carries two columns. `baseline` is what the code returns today, defects
// included, and it is the only column the suite asserts. `desired` is what the row
// should return once prefix handling and matching are fixed. Because the baseline is
// recorded instead of typed, a wrong or doubled result stays in the corpus instead of
// silently agreeing with whatever the code does.

private let recording = ProcessInfo.processInfo.environment["MUESLI_CORPUS_RECORD"] == "1"

// Report order. A row whose class is missing here would drop out of the report, so
// the shape test checks membership.
private let corpusClassOrder = [
    "prefix",
    "count",
    "line break",
    "delete",
    "doubled output",
    "passthrough",
    "live line",
    "split segment",
]

private struct E: Sendable {
    let word: String
    let replacement: String?
    let threshold: Double

    init(_ word: String, _ replacement: String? = nil, _ threshold: Double = 0.85) {
        self.word = word
        self.replacement = replacement
        self.threshold = threshold
    }

    // A fresh `CustomWord` per use keeps the rows free of identity, which the matcher
    // never reads.
    var customWord: CustomWord {
        CustomWord(word: word, replacement: replacement, matchingThreshold: threshold)
    }
}

private struct ApplyRow: Sendable {
    let id: String
    let cls: String
    let entries: [E]
    let text: String
    let baseline: (text: String, count: Int)
    let desired: (text: String, count: Int)

    init(
        _ id: String,
        _ cls: String,
        _ entries: [E],
        _ text: String,
        baseline: (text: String, count: Int),
        desired: (text: String, count: Int)
    ) {
        self.id = id
        self.cls = cls
        self.entries = entries
        self.text = text
        self.baseline = baseline
        self.desired = desired
    }
}

private struct LiveRow: Sendable {
    let id: String
    let cls: String
    let entries: [E]
    let label: String
    let speaker: String
    let text: String
    let baseline: String
    let desired: String

    init(
        _ id: String,
        _ cls: String,
        _ entries: [E],
        _ label: String,
        _ speaker: String,
        _ text: String,
        baseline: String,
        desired: String
    ) {
        self.id = id
        self.cls = cls
        self.entries = entries
        self.label = label
        self.speaker = speaker
        self.text = text
        self.baseline = baseline
        self.desired = desired
    }
}

private struct Seg: Sendable {
    let start: Double
    let end: Double
    let text: String
    let mic: Bool

    init(_ start: Double, _ end: Double, _ text: String, mic: Bool = false) {
        self.start = start
        self.end = end
        self.text = text
        self.mic = mic
    }

    var speechSegment: SpeechSegment {
        SpeechSegment(start: start, end: end, text: text)
    }
}

private struct PairRow: Sendable {
    let id: String
    let cls: String
    let entries: [E]
    let segments: [Seg]
    let baselineCaptions: [String]
    let baselineSaved: (text: String, count: Int)
    let desiredCaptions: [String]
    let desiredSaved: (text: String, count: Int)

    init(
        _ id: String,
        _ cls: String,
        _ entries: [E],
        _ segments: [Seg],
        baselineCaptions: [String],
        baselineSaved: (text: String, count: Int),
        desiredCaptions: [String],
        desiredSaved: (text: String, count: Int)
    ) {
        self.id = id
        self.cls = cls
        self.entries = entries
        self.segments = segments
        self.baselineCaptions = baselineCaptions
        self.baselineSaved = baselineSaved
        self.desiredCaptions = desiredCaptions
        self.desiredSaved = desiredSaved
    }
}

private struct ApplyOutcome: Sendable {
    let text: String
    let count: Int
}

private struct PairOutcome: Sendable {
    let captions: [String]
    let saved: String
    let count: Int
    // The saved text as `apply` returned it. The second pass reads this, not the
    // rewritten copy, so the count describes the text the first pass really produced.
    let rawSaved: String
}

private struct Verdict: Sendable {
    let id: String
    let cls: String
    let kind: String
    let actual: String
    let desired: String
    let met: Bool
    let secondPass: Int
}

private let stampPattern = #"\[[0-9]{2}:[0-9]{2}:[0-9]{2}\]"#

// The formatter prints wall-clock time in the machine's time zone, so a corpus cannot
// compare those digits. Only the stamp is rewritten; speaker and body stay as emitted.
private func replaceStamps(_ text: String) -> String {
    text.replacingOccurrences(of: stampPattern, with: "[00:00:00]", options: .regularExpression)
}

private func runApply(_ row: ApplyRow) -> ApplyOutcome {
    let result = MeetingVocabulary.apply(to: row.text, customWords: row.entries.map(\.customWord))
    return ApplyOutcome(text: result.text, count: result.changedLineCount)
}

private func runLive(_ row: LiveRow) -> String {
    MeetingVocabulary.liveLine(
        timestampLabel: row.label,
        speaker: row.speaker,
        text: row.text,
        customWords: row.entries.map(\.customWord)
    )
}

private func runPair(_ row: PairRow) -> PairOutcome {
    let words = row.entries.map(\.customWord)
    let captions = row.segments.map { segment in
        MeetingVocabulary.liveLine(
            timestampLabel: "00:00:00",
            speaker: segment.mic ? "You" : "Others",
            text: segment.text,
            customWords: words
        )
    }
    let merged = TranscriptFormatter.merge(
        micSegments: row.segments.filter(\.mic).map(\.speechSegment),
        systemSegments: row.segments.filter { !$0.mic }.map(\.speechSegment),
        meetingStart: Date(timeIntervalSince1970: 0)
    )
    let applied = MeetingVocabulary.apply(to: merged, customWords: words)
    return PairOutcome(
        captions: captions,
        saved: replaceStamps(applied.text),
        count: applied.changedLineCount,
        rawSaved: applied.text
    )
}

private func verdict(_ row: ApplyRow) -> Verdict {
    let words = row.entries.map(\.customWord)
    let result = MeetingVocabulary.apply(to: row.text, customWords: words)
    return Verdict(
        id: row.id,
        cls: row.cls,
        kind: "apply",
        actual: "(text: \(result.text.debugDescription), count: \(result.changedLineCount))",
        desired: "(text: \(row.desired.text.debugDescription), count: \(row.desired.count))",
        met: result.text == row.desired.text && result.changedLineCount == row.desired.count,
        secondPass: MeetingVocabulary.apply(to: result.text, customWords: words).changedLineCount
    )
}

private func verdict(_ row: LiveRow) -> Verdict {
    let words = row.entries.map(\.customWord)
    let line = MeetingVocabulary.liveLine(
        timestampLabel: row.label,
        speaker: row.speaker,
        text: row.text,
        customWords: words
    )
    return Verdict(
        id: row.id,
        cls: row.cls,
        kind: "live",
        actual: line.debugDescription,
        desired: row.desired.debugDescription,
        met: line == row.desired,
        secondPass: MeetingVocabulary.apply(to: line, customWords: words).changedLineCount
    )
}

private func verdict(_ row: PairRow) -> Verdict {
    let words = row.entries.map(\.customWord)
    let outcome = runPair(row)
    let met = outcome.captions == row.desiredCaptions
        && outcome.saved == row.desiredSaved.text
        && outcome.count == row.desiredSaved.count
    return Verdict(
        id: row.id,
        cls: row.cls,
        kind: "pair",
        actual: "(captions: \(outcome.captions.debugDescription), saved: \(outcome.saved.debugDescription), count: \(outcome.count))",
        desired: "(captions: \(row.desiredCaptions.debugDescription), saved: \(row.desiredSaved.text.debugDescription), count: \(row.desiredSaved.count))",
        met: met,
        secondPass: MeetingVocabulary.apply(to: outcome.rawSaved, customWords: words).changedLineCount
    )
}

private let applyRows: [ApplyRow] = [
    ApplyRow("prefix-label-never-replaced", "prefix", [E("Speaker", "Spreker"), E("You", "Jij")], "[10:00:05] Speaker 1: the speaker said you\n[10:00:09] You: fine", baseline: ("[10:00:05] Speaker 1: the Spreker said Jij\n[10:00:09] You: fine", 1), desired: ("[10:00:05] Speaker 1: the Spreker said Jij\n[10:00:09] You: fine", 1)),
    ApplyRow("prefix-short-timestamp", "prefix", [E("Zorvanta")], "[10:00] Others: we met zorvanta", baseline: ("[10:00] Others: we met Zorvanta", 1), desired: ("[10:00] Others: we met Zorvanta", 1)),
    ApplyRow("prefix-entry-equals-label", "prefix", [E("Others", "Anderen")], "[10:00:05] Others: others said hi", baseline: ("[10:00:05] Others: Anderen said hi", 1), desired: ("[10:00:05] Others: Anderen said hi", 1)),
    ApplyRow("prefix-local-speaker", "prefix", [E("Zorvanta")], "[10:00:05] Local speaker 2: zorvanta joined", baseline: ("[10:00:05] Local speaker 2: Zorvanta joined", 1), desired: ("[10:00:05] Local speaker 2: Zorvanta joined", 1)),
    ApplyRow("prefix-unknown-and-multiple-speakers", "prefix", [E("Zorvanta")], "[10:00:05] Unknown speaker: zorvanta\n[10:00:09] Multiple speakers: zorvanta", baseline: ("[10:00:05] Unknown speaker: Zorvanta\n[10:00:09] Multiple speakers: Zorvanta", 2), desired: ("[10:00:05] Unknown speaker: Zorvanta\n[10:00:09] Multiple speakers: Zorvanta", 2)),
    ApplyRow("prefix-label-over-limit", "prefix", [E("Zorvanta")], "[10:00:05] xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx: zorvanta", baseline: ("[10:00:05] xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx: Zorvanta", 1), desired: ("[10:00:05] xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx: Zorvanta", 1)),
    ApplyRow("prefix-colon-in-body", "prefix", [E("Zorvanta")], "[10:00:05] You: note: zorvanta", baseline: ("[10:00:05] You: note: Zorvanta", 1), desired: ("[10:00:05] You: note: Zorvanta", 1)),
    ApplyRow("prefix-plain-line", "prefix", [E("Zorvanta")], "we met zorvanta", baseline: ("we met Zorvanta", 1), desired: ("we met Zorvanta", 1)),
    ApplyRow("prefix-bracket-inside-body", "prefix", [E("Zorvanta")], "[10:00:05] You: at [10:05] zorvanta", baseline: ("[10:00:05] You: at [10:05] Zorvanta", 1), desired: ("[10:00:05] You: at [10:05] Zorvanta", 1)),
    ApplyRow("prefix-lookalike-without-space", "prefix", [E("Zorvanta")], "[10:00:05]You: zorvanta", baseline: ("[10:00:05]You: Zorvanta", 1), desired: ("[10:00:05]You: Zorvanta", 1)),
    ApplyRow("count-two-replacements-one-line", "count", [E("Zorvanta")], "[10:00:05] You: zorvanta met zorvanta", baseline: ("[10:00:05] You: Zorvanta met Zorvanta", 1), desired: ("[10:00:05] You: Zorvanta met Zorvanta", 1)),
    ApplyRow("count-mixed-lines", "count", [E("Zorvanta")], "[10:00:05] You: zorvanta\n[10:00:09] Others: hello\n[10:00:12] You: zorvanta", baseline: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: hello\n[10:00:12] You: Zorvanta", 2), desired: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: hello\n[10:00:12] You: Zorvanta", 2)),
    ApplyRow("count-no-match", "count", [E("Zorvanta")], "[10:00:05] You: hello there\n[10:00:09] Others: bye", baseline: ("[10:00:05] You: hello there\n[10:00:09] Others: bye", 0), desired: ("[10:00:05] You: hello there\n[10:00:09] Others: bye", 0)),
    ApplyRow("count-blank-lines-kept", "count", [E("Zorvanta")], "\n\n[10:00:05] You: zorvanta\n", baseline: ("\n\n[10:00:05] You: Zorvanta\n", 1), desired: ("\n\n[10:00:05] You: Zorvanta\n", 1)),
    ApplyRow("count-already-right", "count", [E("Zorvanta")], "[10:00:05] You: we met Zorvanta", baseline: ("[10:00:05] You: we met Zorvanta", 0), desired: ("[10:00:05] You: we met Zorvanta", 0)),
    ApplyRow("count-empty-body", "count", [E("Zorvanta")], "[10:00:05] You: ", baseline: ("[10:00:05] You: ", 0), desired: ("[10:00:05] You: ", 0)),
    ApplyRow("count-fuzzy-and-exact-lines", "count", [E("Zorvanta")], "[10:00:05] You: Sorvanta\n[10:00:09] Others: zorvanta", baseline: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: Zorvanta", 2), desired: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: Zorvanta", 2)),
    ApplyRow("count-trailing-newline", "count", [E("Zorvanta")], "[10:00:05] You: zorvanta\n", baseline: ("[10:00:05] You: Zorvanta\n", 1), desired: ("[10:00:05] You: Zorvanta\n", 1)),
    ApplyRow("line-break-between-lines", "line break", [E("Zorvanta")], "[10:00:05] You: call zorvanta\n[10:00:09] Others: we ship friday", baseline: ("[10:00:05] You: call Zorvanta\n[10:00:09] Others: we ship friday", 1), desired: ("[10:00:05] You: call Zorvanta\n[10:00:09] Others: we ship friday", 1)),
    ApplyRow("line-break-crlf", "line break", [E("Zorvanta")], "[10:00:05] You: call zorvanta\r\n[10:00:09] Others: we ship friday", baseline: ("[10:00:05] You: call Zorvanta] Others: we ship friday", 1), desired: ("[10:00:05] You: call Zorvanta\r\n[10:00:09] Others: we ship friday", 1)),
    ApplyRow("line-break-inside-replacement", "line break", [E("zorvanta", "Zorvanta\nLabs")], "[10:00:05] You: call zorvanta now", baseline: ("[10:00:05] You: call Zorvanta\nLabs now", 1), desired: ("[10:00:05] You: call Zorvanta Labs now", 1)),
    ApplyRow("line-break-tab-in-line", "line break", [E("Zorvanta")], "[10:00:05] You: we use zorvanta\tdaily", baseline: ("[10:00:05] You: we use Zorvanta", 1), desired: ("[10:00:05] You: we use Zorvanta\tdaily", 1)),
    ApplyRow("line-break-continuation-line", "line break", [E("Zorvanta")], "[10:00:05] You: line one zorvanta\nSorvanta said", baseline: ("[10:00:05] You: line one Zorvanta\nZorvanta said", 2), desired: ("[10:00:05] You: line one Zorvanta\nZorvanta said", 2)),
    ApplyRow("line-break-bullet-lines", "line break", [E("Zorvanta")], "[10:00:05] You: - call zorvanta\n- we ship friday", baseline: ("[10:00:05] You: - call Zorvanta\n- we ship friday", 1), desired: ("[10:00:05] You: - call Zorvanta\n- we ship friday", 1)),
    ApplyRow("delete-middle", "delete", [E("um", "")], "[10:00:05] You: we um went", baseline: ("[10:00:05] You: we  went", 1), desired: ("[10:00:05] You: we went", 1)),
    ApplyRow("delete-start", "delete", [E("um", "")], "[10:00:05] You: um we went", baseline: ("[10:00:05] You:  we went", 1), desired: ("[10:00:05] You: we went", 1)),
    ApplyRow("delete-end", "delete", [E("um", "")], "[10:00:05] You: we went um", baseline: ("[10:00:05] You: we went ", 1), desired: ("[10:00:05] You: we went", 1)),
    ApplyRow("delete-whole-body", "delete", [E("um", "")], "[10:00:05] You: um", baseline: ("[10:00:05] You: ", 1), desired: ("[10:00:05] You: ", 1)),
    ApplyRow("delete-twice", "delete", [E("um", "")], "[10:00:05] You: we um um went", baseline: ("[10:00:05] You: we   went", 1), desired: ("[10:00:05] You: we went", 1)),
    ApplyRow("delete-two-lines", "delete", [E("um", "")], "[10:00:05] You: um yes\n[10:00:09] Others: no um", baseline: ("[10:00:05] You:  yes\n[10:00:09] Others: no ", 2), desired: ("[10:00:05] You: yes\n[10:00:09] Others: no", 2)),
    ApplyRow("doubled-tail-already-right", "doubled output", [E("Zorvanta", "Zorvanta Labs")], "[10:00:05] You: Zorvanta Labs shipped", baseline: ("[10:00:05] You: Zorvanta Labs Labs shipped", 1), desired: ("[10:00:05] You: Zorvanta Labs shipped", 0)),
    ApplyRow("doubled-expansion-plain", "doubled output", [E("Zorvanta", "Zorvanta Labs")], "[10:00:05] You: we met zorvanta", baseline: ("[10:00:05] You: we met Zorvanta Labs", 1), desired: ("[10:00:05] You: we met Zorvanta Labs", 1)),
    ApplyRow("doubled-edge-period-already-right", "doubled output", [E("Halvern Inc.")], "[10:00:05] You: we use Halvern Inc. today", baseline: ("[10:00:05] You: we use Halvern Inc.. today", 1), desired: ("[10:00:05] You: we use Halvern Inc. today", 0)),
    ApplyRow("doubled-edge-period-lowercase", "doubled output", [E("Halvern Inc.")], "[10:00:05] You: we use halvern inc. today", baseline: ("[10:00:05] You: we use Halvern Inc.. today", 1), desired: ("[10:00:05] You: we use Halvern Inc. today", 1)),
    ApplyRow("doubled-phrase-tail-already-right", "doubled output", [E("Zorvanta Halvern", "Zorvanta Halvern Labs")], "[10:00:05] You: the Zorvanta Halvern Labs deal", baseline: ("[10:00:05] You: the Zorvanta Halvern Labs Labs deal", 1), desired: ("[10:00:05] You: the Zorvanta Halvern Labs deal", 0)),
    ApplyRow("passthrough-empty-text", "passthrough", [E("Zorvanta")], "", baseline: ("", 0), desired: ("", 0)),
    ApplyRow("passthrough-whitespace-only", "passthrough", [E("Zorvanta")], "   \n  ", baseline: ("   \n  ", 0), desired: ("   \n  ", 0)),
    ApplyRow("passthrough-spaces-kept", "passthrough", [E("Zorvanta")], "[10:00:05] You: a  b  c", baseline: ("[10:00:05] You: a  b  c", 0), desired: ("[10:00:05] You: a  b  c", 0)),
    ApplyRow("passthrough-empty-dictionary", "passthrough", [], "[10:00:05] You: we met zorvanta", baseline: ("[10:00:05] You: we met zorvanta", 0), desired: ("[10:00:05] You: we met zorvanta", 0)),
    ApplyRow("prefix-over-limit-label-term", "prefix", [E("Zorvanta", "Zorvanta Labs")], "[10:00:05] Zorvanta regional planning group call notes: we met zorvanta", baseline: ("[10:00:05] Zorvanta Labs regional planning group call notes: we met Zorvanta Labs", 1), desired: ("[10:00:05] Zorvanta regional planning group call notes: we met Zorvanta Labs", 1)),
    ApplyRow("count-three-changed-lines", "count", [E("Zorvanta")], "[10:00:05] You: zorvanta\n[10:00:09] Others: zorvanta again\n[10:00:12] You: ok\n[10:00:15] Others: zorvanta", baseline: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: Zorvanta again\n[10:00:12] You: ok\n[10:00:15] Others: Zorvanta", 3), desired: ("[10:00:05] You: Zorvanta\n[10:00:09] Others: Zorvanta again\n[10:00:12] You: ok\n[10:00:15] Others: Zorvanta", 3)),
    ApplyRow("line-break-cr-only", "line break", [E("Zorvanta")], "[10:00:05] You: call zorvanta\r[10:00:09] Others: we ship friday", baseline: ("[10:00:05] You: call Zorvanta] Others: we ship friday", 1), desired: ("[10:00:05] You: call Zorvanta\r[10:00:09] Others: we ship friday", 1)),
    ApplyRow("delete-before-comma", "delete", [E("um", "")], "[10:00:05] You: we said, um, yes", baseline: ("[10:00:05] You: we said, , yes", 1), desired: ("[10:00:05] You: we said, yes", 1)),
]

private let liveRows: [LiveRow] = [
    LiveRow("live-line-builds-prefix", "live line", [E("Zorvanta")], "10:00:05", "You", "we met zorvanta", baseline: "[10:00:05] You: we met Zorvanta", desired: "[10:00:05] You: we met Zorvanta"),
    LiveRow("live-speaker-name-kept", "live line", [E("You", "Jij")], "10:00:05", "You", "you said", baseline: "[10:00:05] You: Jij said", desired: "[10:00:05] You: Jij said"),
    LiveRow("live-empty-text", "live line", [E("Zorvanta")], "10:00:05", "You", "", baseline: "[10:00:05] You: ", desired: "[10:00:05] You: "),
    LiveRow("live-line-break-in-text", "live line", [E("Zorvanta")], "10:00:05", "You", "call zorvanta\nwe ship friday", baseline: "[10:00:05] You: call Zorvanta\nwe ship friday", desired: "[10:00:05] You: call Zorvanta\nwe ship friday"),
    LiveRow("live-doubled-tail", "live line", [E("Zorvanta", "Zorvanta Labs")], "10:00:05", "You", "Zorvanta Labs shipped", baseline: "[10:00:05] You: Zorvanta Labs Labs shipped", desired: "[10:00:05] You: Zorvanta Labs shipped"),
    LiveRow("live-phrase-in-one-caption", "live line", [E("Zorvanta Halvern")], "10:00:05", "Others", "we visited zorvanta halvern today", baseline: "[10:00:05] Others: we visited Zorvanta Halvern today", desired: "[10:00:05] Others: we visited Zorvanta Halvern today"),
    LiveRow("live-delete-word", "live line", [E("um", "")], "10:00:05", "You", "we um went", baseline: "[10:00:05] You: we  went", desired: "[10:00:05] You: we went"),
]

private let pairRows: [PairRow] = [
    PairRow("split-phrase-across-segments", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "We visited the zorvanta"), Seg(1.5, 2.5, "halvern on Monday")], baselineCaptions: ["[00:00:00] Others: We visited the zorvanta", "[00:00:00] Others: halvern on Monday"], baselineSaved: ("[00:00:00] Others: We visited the Zorvanta Halvern on Monday", 1), desiredCaptions: ["[00:00:00] Others: We visited the zorvanta", "[00:00:00] Others: halvern on Monday"], desiredSaved: ("[00:00:00] Others: We visited the Zorvanta Halvern on Monday", 1)),
    PairRow("split-glued-pieces", "split segment", [E("Zorvanta")], [Seg(0, 1, "zor"), Seg(1.1, 2, "vanta")], baselineCaptions: ["[00:00:00] Others: Zorvanta", "[00:00:00] Others: Zorvanta"], baselineSaved: ("[00:00:00] Others: Zorvanta", 1), desiredCaptions: ["[00:00:00] Others: zor", "[00:00:00] Others: vanta"], desiredSaved: ("[00:00:00] Others: Zorvanta", 1)),
    PairRow("split-far-apart", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we met zorvanta"), Seg(5, 6, "halvern today")], baselineCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], baselineSaved: ("[00:00:00] Others: we met zorvanta\n[00:00:00] Others: halvern today", 0), desiredCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], desiredSaved: ("[00:00:00] Others: we met zorvanta\n[00:00:00] Others: halvern today", 0)),
    PairRow("split-two-speakers", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we met zorvanta", mic: true), Seg(1.2, 2, "halvern today")], baselineCaptions: ["[00:00:00] You: we met zorvanta", "[00:00:00] Others: halvern today"], baselineSaved: ("[00:00:00] You: we met zorvanta\n[00:00:00] Others: halvern today", 0), desiredCaptions: ["[00:00:00] You: we met zorvanta", "[00:00:00] Others: halvern today"], desiredSaved: ("[00:00:00] You: we met zorvanta\n[00:00:00] Others: halvern today", 0)),
    PairRow("split-comma-between", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we met zorvanta,"), Seg(1.2, 2, "halvern today")], baselineCaptions: ["[00:00:00] Others: we met zorvanta,", "[00:00:00] Others: halvern today"], baselineSaved: ("[00:00:00] Others: we met zorvanta, halvern today", 0), desiredCaptions: ["[00:00:00] Others: we met zorvanta,", "[00:00:00] Others: halvern today"], desiredSaved: ("[00:00:00] Others: we met zorvanta, halvern today", 0)),
    PairRow("split-phrase-inside-one-segment", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we visited zorvanta halvern"), Seg(1.5, 2.5, "on Monday")], baselineCaptions: ["[00:00:00] Others: we visited Zorvanta Halvern", "[00:00:00] Others: on Monday"], baselineSaved: ("[00:00:00] Others: we visited Zorvanta Halvern on Monday", 1), desiredCaptions: ["[00:00:00] Others: we visited Zorvanta Halvern", "[00:00:00] Others: on Monday"], desiredSaved: ("[00:00:00] Others: we visited Zorvanta Halvern on Monday", 1)),
    PairRow("split-one-word-term", "split segment", [E("Zorvanta")], [Seg(0, 1, "we met zorvanta"), Seg(1.5, 2.5, "today")], baselineCaptions: ["[00:00:00] Others: we met Zorvanta", "[00:00:00] Others: today"], baselineSaved: ("[00:00:00] Others: we met Zorvanta today", 1), desiredCaptions: ["[00:00:00] Others: we met Zorvanta", "[00:00:00] Others: today"], desiredSaved: ("[00:00:00] Others: we met Zorvanta today", 1)),
    PairRow("split-gap-inside-window", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we met zorvanta"), Seg(2, 3, "halvern today")], baselineCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], baselineSaved: ("[00:00:00] Others: we met Zorvanta Halvern today", 1), desiredCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], desiredSaved: ("[00:00:00] Others: we met Zorvanta Halvern today", 1)),
    PairRow("split-gap-outside-window", "split segment", [E("Zorvanta Halvern")], [Seg(0, 1, "we met zorvanta"), Seg(3.5, 4.5, "halvern today")], baselineCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], baselineSaved: ("[00:00:00] Others: we met zorvanta\n[00:00:00] Others: halvern today", 0), desiredCaptions: ["[00:00:00] Others: we met zorvanta", "[00:00:00] Others: halvern today"], desiredSaved: ("[00:00:00] Others: we met zorvanta\n[00:00:00] Others: halvern today", 0)),
    PairRow("split-doubled-tail-by-merge", "split segment", [E("Zorvanta", "Zorvanta Labs")], [Seg(0, 1, "we met Zorvanta"), Seg(1.5, 2.5, "Labs deal")], baselineCaptions: ["[00:00:00] Others: we met Zorvanta Labs", "[00:00:00] Others: Labs deal"], baselineSaved: ("[00:00:00] Others: we met Zorvanta Labs Labs deal", 1), desiredCaptions: ["[00:00:00] Others: we met Zorvanta Labs", "[00:00:00] Others: Labs deal"], desiredSaved: ("[00:00:00] Others: we met Zorvanta Labs deal", 0)),
]

private let allRows = applyRows.count + liveRows.count + pairRows.count

@Suite("Meeting vocabulary corpus", .serialized)
struct MeetingVocabularyCorpusTests {

    @Test("baseline column holds")
    func baselineColumnHolds() {
        guard !recording else {
            recordBaselines()
            return
        }

        for row in applyRows {
            let actual = runApply(row)
            #expect(
                actual.text == row.baseline.text,
                "row \(row.id): baseline text \(row.baseline.text.debugDescription), actual \(actual.text.debugDescription)"
            )
            #expect(
                actual.count == row.baseline.count,
                "row \(row.id): baseline count \(row.baseline.count), actual \(actual.count)"
            )
        }

        for row in liveRows {
            let actual = runLive(row)
            #expect(
                actual == row.baseline,
                "row \(row.id): baseline \(row.baseline.debugDescription), actual \(actual.debugDescription)"
            )
        }

        for row in pairRows {
            let actual = runPair(row)
            #expect(
                actual.captions == row.baselineCaptions,
                "row \(row.id): baseline captions \(row.baselineCaptions.debugDescription), actual \(actual.captions.debugDescription)"
            )
            #expect(
                actual.saved == row.baselineSaved.text,
                "row \(row.id): baseline saved \(row.baselineSaved.text.debugDescription), actual \(actual.saved.debugDescription)"
            )
            #expect(
                actual.count == row.baselineSaved.count,
                "row \(row.id): baseline saved count \(row.baselineSaved.count), actual \(actual.count)"
            )
        }
    }

    @Test("speaker prefix split")
    func speakerPrefixSplit() {
        let forty = String(repeating: "x", count: 40)
        let fortyOne = String(repeating: "x", count: 41)
        let cases: [(line: String, prefix: String, body: String)] = [
            ("[10:00:05] Speaker 1: hi", "[10:00:05] Speaker 1: ", "hi"),
            ("[10:00] Others: hi", "[10:00] Others: ", "hi"),
            ("[10:00:05] Local speaker 2: hi", "[10:00:05] Local speaker 2: ", "hi"),
            ("[10:00:05] Multiple speakers: hi", "[10:00:05] Multiple speakers: ", "hi"),
            ("[10:00:05] Unknown speaker: hi", "[10:00:05] Unknown speaker: ", "hi"),
            ("plain line without a stamp", "", "plain line without a stamp"),
            ("[10:00:05] \(fortyOne): hi", "", "[10:00:05] \(fortyOne): hi"),
            ("[10:00:05] \(forty): hi", "[10:00:05] \(forty): ", "hi"),
        ]

        for testCase in cases {
            let split = MeetingVocabulary.splitSpeakerPrefix(Substring(testCase.line))
            #expect(
                String(split.prefix) == testCase.prefix,
                "prefix of \(testCase.line.debugDescription)"
            )
            #expect(
                String(split.body) == testCase.body,
                "body of \(testCase.line.debugDescription)"
            )
        }
    }

    @Test("corpus shape")
    func corpusShape() {
        let ids = applyRows.map(\.id) + liveRows.map(\.id) + pairRows.map(\.id)
        let duplicates = ids.filter { id in ids.filter { $0 == id }.count > 1 }
        #expect(ids.count == allRows)
        #expect(Set(ids).count == ids.count, "duplicate row ids: \(Set(duplicates).sorted())")

        let classes = applyRows.map(\.cls) + liveRows.map(\.cls) + pairRows.map(\.cls)
        let unknown = Set(classes).subtracting(corpusClassOrder)
        #expect(unknown.isEmpty, "classes outside the report order: \(unknown.sorted())")

        for cls in corpusClassOrder {
            let count = classes.filter { $0 == cls }.count
            let minimum = cls == "split segment" ? 5 : 3
            #expect(count >= minimum, "class \(cls) holds \(count) rows, needs \(minimum)")
        }
    }

    // The report compares the two columns and asserts nothing about `desired`, so it is
    // a progress readout rather than a gate. `desired met` counts the rows whose actual
    // result already equals the desired one: text and count for an apply row, the
    // rendered line for a live row, and captions plus saved text plus count for a pair
    // row. `open` is the remainder. `second pass` adds up, over the class, the number of
    // lines `apply` would change again when it is handed the actual text the first pass
    // produced — for a pair row the saved text before the timestamp rewrite — so a fix
    // that only relabels words it already rewrote shows up as a second pass instead of
    // silence. A fix lands one row at a time, so the counts have to move per row.
    @Test("report")
    func report() {
        let rows = applyRows.map { verdict($0) }
            + liveRows.map { verdict($0) }
            + pairRows.map { verdict($0) }
        let ordered = corpusClassOrder.flatMap { cls in rows.filter { $0.cls == cls } }

        print("| class | rows | desired met | open | second pass |")
        print("|---|---|---|---|---|")
        for cls in corpusClassOrder {
            print(classLine(cls, ordered.filter { $0.cls == cls }))
        }
        print(classLine("all", ordered))

        print("")
        print("| row | class | kind | actual | desired |")
        print("|---|---|---|---|---|")
        for row in ordered where !row.met {
            print("| \(row.id) | \(row.cls) | \(row.kind) | \(row.actual) | \(row.desired) |")
        }
    }

    private func classLine(_ name: String, _ rows: [Verdict]) -> String {
        let met = rows.filter(\.met).count
        let secondPass = rows.reduce(0) { $0 + $1.secondPass }
        return "| \(name) | \(rows.count) | \(met) | \(rows.count - met) | \(secondPass) |"
    }

    private func recordBaselines() {
        for row in applyRows {
            let actual = runApply(row)
            print("RECORD \(row.id) text=\(actual.text.debugDescription) count=\(actual.count)")
        }
        for row in liveRows {
            print("RECORD \(row.id) \(runLive(row).debugDescription)")
        }
        for row in pairRows {
            let actual = runPair(row)
            let captions = "[" + actual.captions.map { $0.debugDescription }.joined(separator: ", ") + "]"
            print("RECORD \(row.id) captions=\(captions) saved=\(actual.saved.debugDescription) count=\(actual.count)")
        }
    }
}
