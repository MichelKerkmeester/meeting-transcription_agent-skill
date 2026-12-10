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

    /// The controller reads config.json before the relay listens, so a command line write in
    /// between posts a notice nobody hears. Building the relay takes the file's list in at once.
    @Test("a word the command line wrote before the relay listened is taken in when the relay is built")
    func relayTakesInAWordWrittenBeforeItListened() throws {
        let world = try world()
        defer { world.remove() }
        let missed = try commandLineAdds("Quellmark", in: world)
        #expect(world.controller.config.customWords == [Self.zentrabox])

        let relay = DictionaryExternalChangeRelay(controller: world.controller, configURL: world.configURL)
        defer { relay.stop() }

        #expect(world.controller.config.customWords == [Self.zentrabox, missed])
        world.controller.updateConfig { $0.soundEnabled.toggle() }
        #expect(DictionaryConfigFile.readBack(world.configURL) == [Self.zentrabox, missed])
    }

    /// The relay protects nothing unless the running app builds it. A test cannot call `start()`:
    /// it builds the status bar and history windows, arms the global hotkey monitors, removes stale
    /// audio devices and reads the real support folder. So this reads the body of `start()` from
    /// its source and asks for the statement that builds the relay on the controller's config file.
    @Test("the app's startup builds the relay on the controller's own config file")
    func startBuildsTheRelay() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("sources/muesli-native-app/muesli-controller.swift"), encoding: .utf8)
        let lines = source.components(separatedBy: "\n")
        // Closures inside `start()` sit deeper, so the first line that is only a four-space brace ends it.
        let opening = try #require(lines.firstIndex(of: "    func start() {"))
        let closing = try #require(lines[opening...].firstIndex(of: "    }"))
        let body = lines[opening..<closing].map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(body.contains(
            "dictionaryExternalChangeRelay = DictionaryExternalChangeRelay(controller: self, configURL: configStore.configPath())"
        ))
    }

    /// Takes the call the notice is sent through instead of handing it to the system.
    private final class RecordingPoster: DictionaryChanges.Poster {
        struct Post: Equatable {
            let name: Notification.Name
            let object: String?
            let deliverImmediately: Bool
        }

        var posts: [Post] = []

        func postNotificationName(_ name: Notification.Name, object: String?, userInfo: [AnyHashable: Any]?, deliverImmediately: Bool) {
            posts.append(Post(name: name, object: object, deliverImmediately: deliverImmediately))
        }
    }

    /// AppKit suspends distributed delivery while an app is inactive, and the relay registers with
    /// the default suspension behavior, which coalesces the notice until the app activates. Muesli
    /// lives in the menu bar and is inactive while someone runs the command in Terminal, so only a
    /// notice posted for immediate delivery reaches the relay before the app's next save. A unit
    /// test cannot suspend delivery, so this reads the flag the notice is posted with.
    @Test("the command line's notice is posted for immediate delivery past an inactive app's suspension")
    func noticeIsPostedForImmediateDelivery() {
        let poster = RecordingPoster()
        DictionaryChanges.postAcrossProcesses(through: poster)
        #expect(poster.posts == [
            RecordingPoster.Post(name: DictionaryChanges.crossProcessDidChange, object: nil, deliverImmediately: true),
        ])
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
            // A save here would write the app's whole config over a file someone is still fixing.
            if let bytes {
                #expect(try Data(contentsOf: world.configURL) == bytes)
            } else {
                #expect(!FileManager.default.fileExists(atPath: world.configURL.path))
            }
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

    /// A stored word without an id gets a new random id each time it is read, so a check at launch
    /// that compared ids would find a difference on every start and save the whole config with no
    /// command line write behind it, dropping keys the app does not know.
    @Test("building the relay on a file whose words carry no ids but match the app's words writes nothing")
    func installOverWordsWithoutIDsCausesNoSave() throws {
        let world = try world()
        defer { world.remove() }
        var object = try jsonObject(world.configURL)
        let words = try #require(object["custom_words"] as? [[String: Any]])
        object["custom_words"] = words.map { word -> [String: Any] in
            var stripped = word
            stripped.removeValue(forKey: "id")
            return stripped
        }
        object["unknown_future_key"] = "SENTINEL-FUTURE-0002"
        try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: world.configURL)
        let before = try Data(contentsOf: world.configURL)
        let read = try #require(DictionaryConfigFile.readBack(world.configURL))
        #expect(read.map(\.word) == ["Zentrabox"])
        #expect(read.map(\.id) != [Self.zentrabox.id])

        let relay = DictionaryExternalChangeRelay(controller: world.controller, configURL: world.configURL)
        defer { relay.stop() }

        #expect(try Data(contentsOf: world.configURL) == before)
        #expect(world.controller.config.customWords == [Self.zentrabox])
    }

    /// The launch check ignores only ids, so a file that keeps the app's word count but changes one
    /// stored field of a word must still be taken in, or that command line edit is lost at the next save.
    @Test("building the relay on a file that changes one field of a word, with the same count, takes the change in")
    func installTakesInAOneFieldChange() throws {
        var variants: [(field: String, change: (inout CustomWord) -> Void)] = []
        variants.append(("word", { $0.word = "Zentrabux" }))
        variants.append(("replacement", { $0.replacement = "ZentraBox" }))
        variants.append(("matchingThreshold", { $0.matchingThreshold = 0.9 }))
        variants.append(("addedAt", { $0.addedAt = Date(timeIntervalSince1970: 1_800_086_400) }))
        variants.append(("tags", { $0.tags = ["work"] }))

        for variant in variants {
            let world = try world()
            defer { world.remove() }
            var changed = Self.zentrabox
            variant.change(&changed)
            #expect(changed != Self.zentrabox, "\(variant.field)")
            let snapshot = try DictionaryConfigFile.read(world.configURL)
            #expect(try DictionaryConfigFile.write([changed], over: snapshot).verified, "\(variant.field)")
            let stored = try #require(DictionaryConfigFile.readBack(world.configURL))
            #expect(stored == [changed], "\(variant.field)")
            #expect(world.controller.config.customWords == [Self.zentrabox], "\(variant.field)")

            let relay = DictionaryExternalChangeRelay(controller: world.controller, configURL: world.configURL)
            defer { relay.stop() }

            #expect(world.controller.config.customWords == [changed], "\(variant.field)")
        }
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
