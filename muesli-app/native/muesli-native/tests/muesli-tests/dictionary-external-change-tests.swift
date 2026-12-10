// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary External Change Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// The app holds its config in memory and saves all of it on any setting change, so a
/// dictionary the command line wrote to config.json is lost at the app's next save unless
/// the app takes it in first. Every test runs an app controller on a temporary support
/// folder with invented words, never on the operator's settings.
@MainActor
@Suite("Dictionary external change", .serialized)
struct DictionaryExternalChangeTests {
    private struct World {
        let root: URL
        let store: ConfigStore
        let controller: MuesliController

        var configURL: URL { store.configPath() }

        func remove() { try? FileManager.default.removeItem(at: root) }
    }

    private static let zentrabox = CustomWord(
        id: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!,
        word: "Zentrabox",
        replacement: "Zentrabox",
        addedAt: Date(timeIntervalSince1970: 1_800_000_000)
    )

    private func world() throws -> World {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dictionary-relay-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let database = DictationStore(databaseURL: root.appendingPathComponent("test.db"))
        try database.migrateIfNeeded()
        let store = makeTestConfigStore(supportDirectory: root)
        var config = AppConfig()
        config.customWords = [Self.zentrabox]
        store.save(config)
        let controller = MuesliController(
            runtime: .init(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: database,
            configStore: store
        )
        return World(root: root, store: store, controller: controller)
    }

    /// What the command line does: read the file, add one word and write only the dictionary back.
    private func commandLineAdds(_ text: String, in world: World) throws -> CustomWord {
        let word = CustomWord(word: text, replacement: text, addedAt: Date(timeIntervalSince1970: 1_800_000_100))
        let snapshot = try DictionaryConfigFile.read(world.configURL)
        let result = try DictionaryConfigFile.write(snapshot.words + [word], over: snapshot)
        #expect(result.verified)
        return word
    }

    private func waitUntil(seconds: Double = 10, _ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return condition()
    }

    private func jsonObject(_ url: URL) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    @Test("without the relay the app's next save drops a word the command line wrote, and with it the word stays")
    func relayKeepsCommandLineWordsThroughAnAppSave() async throws {
        let world = try world()
        defer { world.remove() }
        #expect(DictionaryChanges.crossProcessDidChange.rawValue == "com.muesli.dictionaryChanged")

        // Without a relay the app keeps its older list and its next save writes it over the file.
        let lost = try commandLineAdds("Quellmark", in: world)
        DictionaryChanges.postAcrossProcesses()
        try await Task.sleep(nanoseconds: 300_000_000)
        world.controller.updateConfig { $0.soundEnabled.toggle() }
        #expect(DictionaryConfigFile.readBack(world.configURL)?.map(\.word) == ["Zentrabox"])
        #expect(!world.controller.config.customWords.contains(lost))

        // With the relay the app takes the file's list in on the notice, so its save carries the word.
        let relay = DictionaryExternalChangeRelay(controller: world.controller, configURL: world.configURL)
        defer { relay.stop() }
        let kept = try commandLineAdds("Varnholt", in: world)
        DictionaryChanges.postAcrossProcesses()
        #expect(await waitUntil { world.controller.config.customWords.contains(kept) })
        world.controller.updateConfig { $0.soundEnabled.toggle() }

        let onDisk = try #require(DictionaryConfigFile.readBack(world.configURL))
        #expect(onDisk.map(\.word) == ["Zentrabox", "Varnholt"])
        #expect(onDisk.last == kept)
        #expect(world.controller.config.customWords == onDisk)
        #expect(world.controller.appState.config.customWords == onDisk)
    }

    @Test("a dictionary the relay cannot read leaves the app's copy as it was")
    func unreadableDictionaryLeavesTheAppCopy() throws {
        let world = try world()
        defer { world.remove() }
        let held = world.controller.config.customWords
        let object = try jsonObject(world.configURL)
        var broken = object
        broken["custom_words"] = "not a list of words"
        var absent = object
        absent.removeValue(forKey: "custom_words")

        // A value that does not decode, a file without the key, a file that is not JSON and no file at all.
        let cases: [Data?] = [
            try JSONSerialization.data(withJSONObject: broken),
            try JSONSerialization.data(withJSONObject: absent),
            Data("not json at all".utf8),
            nil,
        ]
        for bytes in cases {
            if let bytes {
                try bytes.write(to: world.configURL)
            } else {
                try FileManager.default.removeItem(at: world.configURL)
            }
            #expect(!DictionaryExternalChangeRelay.reload(configURL: world.configURL, into: world.controller))
            #expect(world.controller.config.customWords == held)
        }
    }

    @Test("a notice that brings no new words makes the app write nothing")
    func sameWordsCauseNoSave() throws {
        let world = try world()
        defer { world.remove() }
        // A key the app does not know stays in the file only while the app does not save it.
        var marked = try jsonObject(world.configURL)
        marked["unknown_future_key"] = "SENTINEL-FUTURE-0001"
        try JSONSerialization.data(withJSONObject: marked, options: [.prettyPrinted, .sortedKeys]).write(to: world.configURL)
        let before = try Data(contentsOf: world.configURL)

        #expect(!DictionaryExternalChangeRelay.reload(configURL: world.configURL, into: world.controller))

        #expect(try Data(contentsOf: world.configURL) == before)
        #expect(world.controller.config.customWords == [Self.zentrabox])
    }

    @Test("a stopped relay takes nothing in while a running one does")
    func stoppedRelayIsSilent() async throws {
        let stoppedWorld = try world()
        let liveWorld = try world()
        defer { stoppedWorld.remove(); liveWorld.remove() }
        let stopped = DictionaryExternalChangeRelay(controller: stoppedWorld.controller, configURL: stoppedWorld.configURL)
        let live = DictionaryExternalChangeRelay(controller: liveWorld.controller, configURL: liveWorld.configURL)
        defer { live.stop() }
        stopped.stop()

        _ = try commandLineAdds("Quellmark", in: stoppedWorld)
        let liveWord = try commandLineAdds("Quellmark", in: liveWorld)
        DictionaryChanges.postAcrossProcesses()

        // The running relay proves the notice arrived, so the quiet of the stopped one is not a slow delivery.
        #expect(await waitUntil { liveWorld.controller.config.customWords.contains(liveWord) })
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(stoppedWorld.controller.config.customWords == [Self.zentrabox])
    }

    @Test("a relay dropped without a stop stops listening")
    func droppedRelayStopsListening() async throws {
        let droppedWorld = try world()
        let liveWorld = try world()
        defer { droppedWorld.remove(); liveWorld.remove() }
        var dropped: DictionaryExternalChangeRelay? = DictionaryExternalChangeRelay(
            controller: droppedWorld.controller,
            configURL: droppedWorld.configURL
        )
        let live = DictionaryExternalChangeRelay(controller: liveWorld.controller, configURL: liveWorld.configURL)
        defer { live.stop() }
        dropped = nil

        _ = try commandLineAdds("Quellmark", in: droppedWorld)
        let liveWord = try commandLineAdds("Quellmark", in: liveWorld)
        DictionaryChanges.postAcrossProcesses()

        #expect(await waitUntil { liveWorld.controller.config.customWords.contains(liveWord) })
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(droppedWorld.controller.config.customWords == [Self.zentrabox])
        _ = dropped
    }
}
