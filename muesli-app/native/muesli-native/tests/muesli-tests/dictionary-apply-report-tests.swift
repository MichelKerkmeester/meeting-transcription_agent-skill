// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Apply Report Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI
@testable import MuesliNativeApp

/// The matcher and the transcript line rule report each replacement they make,
/// so a command can show what the dictionary would change without saving it.
/// The words are invented, and the command runs on a temporary support folder.
@Suite("Dictionary apply report")
struct DictionaryApplyReportTests {
    private let zentrabox = CustomWord(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        word: "Zentrabox",
        replacement: "Zentrabox",
        matchingThreshold: 0.80
    )
    private let plinth = CustomWord(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
        word: "plinth arcade",
        replacement: "Plinth Arcade",
        matchingThreshold: 0.80
    )
    private var words: [CustomWord] { [zentrabox, plinth] }

    private func similarity(_ heard: String, _ entry: String) -> Double {
        CustomWordMatcher.jaroWinklerSimilarity(heard, entry)
    }

    @Test("the reporting matcher returns the text of apply and one record per match in reading order")
    func reportingMatcherRecordsEachMatch() {
        let text = "we met zentrabox, then zentrabax at the plinth arkade today"
        let report = CustomWordMatcher.applyReporting(text: text, customWords: words)

        #expect(report.text == "we met Zentrabox, then Zentrabox at the Plinth Arcade today")
        #expect(CustomWordMatcher.apply(text: text, customWords: words) == report.text)
        #expect(report.replacements == [
            CustomWordReplacement(
                heard: "zentrabox,", entryID: zentrabox.id, entry: "Zentrabox", written: "Zentrabox,",
                similarity: 1.0, kind: .exact
            ),
            CustomWordReplacement(
                heard: "zentrabax", entryID: zentrabox.id, entry: "Zentrabox", written: "Zentrabox",
                similarity: similarity("zentrabax", "zentrabox"), kind: .fuzzy
            ),
            CustomWordReplacement(
                heard: "plinth arkade", entryID: plinth.id, entry: "plinth arcade", written: "Plinth Arcade",
                similarity: (similarity("plinth", "plinth") + similarity("arkade", "arcade")) / 2, kind: .fuzzy
            ),
        ])
        #expect(report.replacements.allSatisfy { $0.changesText })
    }

    @Test("apply keeps returning the reporting matcher's text, and nothing to match reports nothing")
    func applyIsTheReportingText() {
        let samples = [
            "we met zentrabox, then zentrabax at the plinth arkade today",
            "nothing in this line matches",
            "",
            "  two  spaces stay  ",
        ]
        for sample in samples {
            let report = CustomWordMatcher.applyReporting(text: sample, customWords: words)
            #expect(CustomWordMatcher.apply(text: sample, customWords: words) == report.text)
        }
        #expect(CustomWordMatcher.apply(text: samples[0], customWords: words) == "we met Zentrabox, then Zentrabox at the Plinth Arcade today")

        let empty = CustomWordMatcher.applyReporting(text: "", customWords: words)
        #expect(empty.text.isEmpty)
        #expect(empty.replacements.isEmpty)
        let noDictionary = CustomWordMatcher.applyReporting(text: samples[0], customWords: [])
        #expect(noDictionary.text == samples[0])
        #expect(noDictionary.replacements.isEmpty)
        let noMatch = CustomWordMatcher.applyReporting(text: samples[3], customWords: words)
        #expect(Array(noMatch.text.utf8) == Array(samples[3].utf8))
        #expect(noMatch.replacements.isEmpty)
    }

    @Test("splitting a line finds the timestamp and speaker label the app uses")
    func splitFindsTimestampAndSpeaker() {
        let longLabel = String(repeating: "x", count: 41)
        let cases: [(line: String, prefix: String)] = [
            ("[10:00:05] Speaker 1: hello there", "[10:00:05] Speaker 1: "),
            ("[10:00] You: short stamp", "[10:00] You: "),
            ("[10:00:05] \(String(repeating: "y", count: 40)): forty", "[10:00:05] \(String(repeating: "y", count: 40)): "),
            ("[10:00:05] \(longLabel): too long", ""),
            ("plain text: with a colon", ""),
            ("", ""),
        ]
        for testCase in cases {
            let split = MeetingTranscriptDictionary.splitSpeakerPrefix(Substring(testCase.line))
            #expect(String(split.prefix) == testCase.prefix)
            #expect(String(split.prefix) + String(split.body) == testCase.line)
            let app = MeetingVocabulary.splitSpeakerPrefix(Substring(testCase.line))
            #expect(String(app.prefix) == String(split.prefix))
            #expect(String(app.body) == String(split.body))
        }
    }

    @Test("a transcript keeps its timestamps and speaker labels and each replacement names its line")
    func transcriptReportNamesLines() {
        let text = "[10:00:05] Zentrabax: we met zentrabax\n[10:00:09] Ada Synthetic: nothing here\n\n[10:01:00] Speaker 2: at the plinth arkade"
        let report = MeetingTranscriptDictionary.applyReporting(to: text, customWords: words)

        #expect(report.text == "[10:00:05] Zentrabax: we met Zentrabox\n[10:00:09] Ada Synthetic: nothing here\n\n[10:01:00] Speaker 2: at the Plinth Arcade")
        #expect(report.changedLineCount == 2)
        #expect(report.replacements.map(\.line) == [1, 4])
        #expect(report.replacements.map(\.replacement.heard) == ["zentrabax", "plinth arkade"])
        #expect(report.replacements.map(\.replacement.written) == ["Zentrabox", "Plinth Arcade"])
        #expect(report.replacements.map(\.replacement.kind) == [.fuzzy, .fuzzy])
    }

    @Test("the app's meeting vocabulary gives the line rule's text and changed line count")
    func meetingVocabularyIsTheLineRule() {
        let texts = [
            "[10:00:05] Zentrabax: we met zentrabax\n[10:00:09] You: zentrabox again, and zentrabox\n",
            "plain zentrabax line\n[10:00] Speaker 1: at the plinth arkade",
            "",
        ]
        for text in texts {
            let core = MeetingTranscriptDictionary.apply(to: text, customWords: words)
            let report = MeetingTranscriptDictionary.applyReporting(to: text, customWords: words)
            #expect(core.text == report.text)
            #expect(core.changedLineCount == report.changedLineCount)
            #expect(MeetingVocabulary.apply(to: text, customWords: words) == core)
        }
        let second = MeetingTranscriptDictionary.applyReporting(to: texts[0], customWords: words)
        #expect(second.changedLineCount == 2)
        #expect(second.replacements.map(\.line) == [1, 2, 2])
        #expect(MeetingTranscriptDictionary.apply(to: texts[0], customWords: words).changedLineCount == 2)
    }

    @Test("a match that writes the same words is reported but changes no line")
    func sameWordsReportedWithoutChange() {
        let text = "[10:00:05] You: we use Zentrabox daily\n[10:00:09] You: and zentrabax too"
        let report = MeetingTranscriptDictionary.applyReporting(to: text, customWords: [zentrabox])

        #expect(report.text == "[10:00:05] You: we use Zentrabox daily\n[10:00:09] You: and Zentrabox too")
        #expect(report.changedLineCount == 1)
        #expect(report.replacements.map(\.line) == [1, 2])
        #expect(report.replacements.map(\.replacement.changesText) == [false, true])
        #expect(report.replacements[0].replacement.kind == .exact)

        let unchanged = MeetingTranscriptDictionary.applyReporting(to: "[10:00:05] You: Zentrabox", customWords: [zentrabox])
        #expect(unchanged.changedLineCount == 0)
        #expect(unchanged.replacements.count == 1)

        let empty = MeetingTranscriptDictionary.applyReporting(to: "", customWords: [zentrabox])
        #expect(empty.text.isEmpty)
        #expect(empty.changedLineCount == 0)
        #expect(empty.replacements.isEmpty)
    }

    private func applyCommand(_ fixture: DictionaryCLIFixture, _ arguments: [String], stdin: Data = Data()) throws -> (DictionaryApplyPayload, [String]) {
        try DictionaryApplyCommand.parse(arguments + fixture.location).output(standardInput: { stdin })
    }

    private func refusal(_ body: () throws -> Void) -> CLIError? {
        do {
            try body()
            return nil
        } catch let error as CLIError {
            return error
        } catch {
            Issue.record("expected a CLIError, got \(error)")
            return nil
        }
    }

    @Test("the apply command lists each replacement of a text with its line, keeps timestamps and labels and changes no file")
    func applyCommandOnText() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let configBefore = try fixture.configBytes()
        let filesBefore = try fixture.configFiles()
        let text = "[10:00:05] Speaker 1: we met zentrabax\n[10:00:09] Ada Synthetic: nothing here\n[10:01:00] Speaker 2: at the plinth arkade"

        let (payload, warnings) = try applyCommand(fixture, ["--text", text])

        #expect(payload.source == "text")
        #expect(payload.meetingID == nil)
        #expect(payload.text == "[10:00:05] Speaker 1: we met Zentrabox\n[10:00:09] Ada Synthetic: nothing here\n[10:01:00] Speaker 2: at the Plinth Arcade")
        #expect(payload.lineCount == 3)
        #expect(payload.changedLineCount == 2)
        #expect(payload.replacements == [
            DictionaryApplyRow(
                line: 1, heard: "zentrabax", entry: "Zentrabox", entryID: zentrabox.id.uuidString, written: "Zentrabox",
                similarity: similarity("zentrabax", "zentrabox"), kind: "fuzzy", changesText: true
            ),
            DictionaryApplyRow(
                line: 3, heard: "plinth arkade", entry: "plinth arcade", entryID: plinth.id.uuidString, written: "Plinth Arcade",
                similarity: (similarity("plinth", "plinth") + similarity("arkade", "arcade")) / 2, kind: "fuzzy", changesText: true
            ),
        ])
        #expect(warnings.isEmpty)
        #expect(try fixture.configBytes() == configBefore)
        #expect(try fixture.configFiles() == filesBefore)
    }

    @Test("the apply command reads standard input, and --only-changed leaves out a match that writes the words it heard")
    func applyCommandOnStandardInput() throws {
        let fixture = try DictionaryCLIFixture(words: [zentrabox])
        defer { fixture.remove() }
        let input = Data("[10:00:05] You: we use Zentrabox daily\n[10:00:09] You: and zentrabax too\n".utf8)

        let (every, _) = try applyCommand(fixture, ["--stdin"], stdin: input)
        #expect(every.source == "stdin")
        #expect(!every.onlyChanged)
        #expect(every.text == "[10:00:05] You: we use Zentrabox daily\n[10:00:09] You: and Zentrabox too\n")
        #expect(every.replacements.map(\.line) == [1, 2])
        #expect(every.replacements.map(\.changesText) == [false, true])
        #expect(every.replacements.map(\.kind) == ["exact", "fuzzy"])

        let (changed, _) = try applyCommand(fixture, ["--stdin", "--only-changed"], stdin: input)
        #expect(changed.onlyChanged)
        #expect(changed.replacements.map(\.line) == [2])
        #expect(changed.replacements.map(\.heard) == ["zentrabax"])
        #expect(changed.text == every.text)
        #expect(changed.changedLineCount == 1)
    }

    @Test("the apply command reads a meeting's stored transcript and leaves the meeting row and the config as they were")
    func applyCommandOnMeeting() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        let withoutStore = try DictionaryCLIFixture(words: words)
        defer { fixture.remove(); withoutStore.remove() }
        let transcript = "[10:00:05] Speaker 1: we met zentrabax\n[10:00:09] Speaker 2: at the plinth arkade"
        let meetingID = try fixture.meeting(transcript: transcript, notes: "Synthetic notes about zentrabax")
        let rowBefore = try fixture.meetingRow(meetingID)
        let configBefore = try fixture.configBytes()
        let filesBefore = try fixture.configFiles()

        let (payload, _) = try applyCommand(fixture, ["--meeting", "\(meetingID)"])

        #expect(payload.source == "meeting")
        #expect(payload.meetingID == meetingID)
        #expect(payload.text == "[10:00:05] Speaker 1: we met Zentrabox\n[10:00:09] Speaker 2: at the Plinth Arcade")
        #expect(payload.replacements.map(\.line) == [1, 2])
        #expect(payload.replacements.map(\.written) == ["Zentrabox", "Plinth Arcade"])
        #expect(try fixture.meetingRow(meetingID) == rowBefore)
        #expect(try fixture.configBytes() == configBefore)
        #expect(try fixture.configFiles() == filesBefore)

        let unknown = refusal { _ = try applyCommand(fixture, ["--meeting", "404"]) }
        #expect(unknown?.errorBody.code == "not_found")
        #expect(unknown?.exitCode == 3)
        let noStore = refusal { _ = try applyCommand(withoutStore, ["--meeting", "1"]) }
        #expect(noStore?.errorBody.code == "database_unavailable")
        #expect(noStore?.exitCode == 5)
    }

    @Test("the apply command takes exactly one of --text, --stdin and --meeting, and an empty text replaces nothing")
    func applyCommandNeedsOneSource() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let wrong: [[String]] = [
            [],
            ["--text", "zentrabax", "--stdin"],
            ["--text", "zentrabax", "--meeting", "1"],
            ["--stdin", "--meeting", "1"],
        ]
        for arguments in wrong {
            let error = refusal { _ = try applyCommand(fixture, arguments, stdin: Data("zentrabax".utf8)) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
        }

        let (empty, _) = try applyCommand(fixture, ["--text", ""])
        #expect(empty.text.isEmpty)
        #expect(empty.replacements.isEmpty)
    }
}
