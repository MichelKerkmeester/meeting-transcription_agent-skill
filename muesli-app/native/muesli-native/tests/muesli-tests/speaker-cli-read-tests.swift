// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Read Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI

@Suite("Speaker CLI read", .serialized)
struct SpeakerCLIReadTests {
    private func context(_ fixture: SpeakerCLIFixture) -> CLIContext {
        CLIContext(dbPath: fixture.url.path, supportDir: fixture.url.deletingLastPathComponent().path)
    }

    /// A refusal is pinned to its exit status, so a wrong error class cannot pass as the right one.
    @discardableResult
    private func refused<R>(_ exitCode: Int32, _ body: () throws -> R) -> CLIError? {
        do {
            _ = try body()
            Issue.record("expected a refusal with exit \(exitCode), but the call succeeded")
            return nil
        } catch let error as CLIError {
            #expect(error.exitCode == exitCode, "expected exit \(exitCode), got \(error)")
            return error
        } catch {
            Issue.record("expected a CLIError with exit \(exitCode), got \(error)")
            return nil
        }
    }

    private func json<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    @Test("people lists the known people with their confirmed voice samples and never an address")
    func peopleListing() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        _ = try fixture.person(in: meetingID, identifier: "contact:addr", name: "synthetic@example.invalid")
        try fixture.voiceprint(meetingID: meetingID, embedding: fixture.basis(0))
        try fixture.store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: ada)

        let rows = try SpeakerCLI.people(context: context(fixture), query: "", limit: 50)

        let named = try #require(rows.first { $0.personID == ada })
        #expect(named.displayName == "Ada Synthetic")
        #expect(named.voiceSamples == 1)
        let address = try #require(rows.first { $0.identifierOnly })
        #expect(address.displayName == nil)
        #expect(!(try json(rows)).contains("@"))
    }

    @Test("people filters by a query and refuses a limit outside 1 to 100")
    func peopleQueryAndLimit() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        _ = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        _ = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")

        let rows = try SpeakerCLI.people(context: context(fixture), query: "Ben", limit: 10)
        #expect(rows.map(\.displayName) == ["Ben Synthetic"])

        for bad in [0, 101] {
            refused(4) {
                try SpeakerCLI.people(context: self.context(fixture), query: "", limit: bad)
            }
        }
    }

    @Test("show lists each label with its name, suggestions and confidence, from the thresholds of the config file")
    func showLabels() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: ada)
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.7)
        // A raised automatic floor turns 0.7 from high to medium, so the command read the file.
        try Data(#"{"speaker_auto_name_similarity": 0.9, "speaker_suggest_similarity": 0.5}"#.utf8)
            .write(to: fixture.url.deletingLastPathComponent().appendingPathComponent("config.json"))
        defer { try? FileManager.default.removeItem(at: fixture.url.deletingLastPathComponent().appendingPathComponent("config.json")) }

        let payload = try SpeakerCLI.show(context: context(fixture), meetingID: meetingID)

        #expect(payload.meetingID == meetingID)
        let first = try #require(payload.labels.first { $0.label == "Speaker 1" })
        #expect(first.name == "Ada Synthetic")
        #expect(first.source == "user")
        #expect(first.locked)
        let second = try #require(payload.labels.first { $0.label == "Speaker 2" })
        let suggestion = try #require(second.suggestions.first)
        #expect(suggestion.name == "Ben Synthetic")
        #expect(suggestion.confidence == "medium")
        #expect(suggestion.score == 0.7)
    }

    @Test("show prints no vector, address or audio path")
    func showHoldsNoPrivateData() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting(recordingPath: "/tmp/synthetic-recording.m4a")
        let address = try fixture.person(in: meetingID, identifier: "contact:addr", name: "synthetic@example.invalid")
        try fixture.voiceprint(meetingID: meetingID, embedding: fixture.basis(3))
        try fixture.suggest(meetingID: meetingID, label: "Speaker 1", personID: address, score: 0.8)

        let text = try json(try SpeakerCLI.show(context: context(fixture), meetingID: meetingID))

        #expect(!text.localizedCaseInsensitiveContains("embedding"))
        #expect(!text.contains("@"))
        #expect(!text.contains("synthetic-recording"))
        #expect(text.contains(address))
    }

    @Test("show names the missing meeting and the missing database")
    func showFailures() throws {
        let fixture = try SpeakerCLIFixture()
        refused(3) { try SpeakerCLI.show(context: self.context(fixture), meetingID: 404) }
        let absent = CLIContext(dbPath: fixture.url.path + ".absent", supportDir: nil)
        refused(5) { try SpeakerCLI.show(context: absent, meetingID: 1) }
        refused(5) { try SpeakerCLI.people(context: absent, query: "", limit: 10) }
    }
}
