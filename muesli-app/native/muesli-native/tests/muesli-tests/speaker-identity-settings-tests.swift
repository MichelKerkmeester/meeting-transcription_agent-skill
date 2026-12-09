// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Settings Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker identity settings")
@MainActor
struct SpeakerIdentitySettingsTests {
    @Test("A fresh config remembers voices and shows live names")
    func freshConfigEnablesSpeakerSwitches() {
        let config = AppConfig()
        #expect(config.speakerVoiceMemoryEnabled)
        #expect(config.speakerAutoNamingEnabled)
        #expect(config.speakerLiveNamesEnabled)
    }

    @Test("Configs written before speaker settings adopt the placeholder values",
          arguments: [#"{}"#, #"{"user_name":"person-a"}"#])
    func missingSpeakerKeysDecodeToDefaults(json: String) throws {
        let config = try JSONDecoder().decode(AppConfig.self, from: Data(json.utf8))
        #expect(config.speakerVoiceMemoryEnabled)
        #expect(config.speakerAutoNamingEnabled)
        #expect(config.speakerLiveNamesEnabled)
        #expect(abs(config.speakerSuggestSimilarity - 0.50) < 0.000_001)
        #expect(abs(config.speakerAutoNameSimilarity - 0.60) < 0.000_001)
        #expect(abs(config.speakerMatchMargin - 0.05) < 0.000_001)
        #expect(abs(config.speakerMinimumSuggestSeconds - 3) < 0.000_001)
        #expect(abs(config.speakerMinimumTeachSeconds - 10) < 0.000_001)
        #expect(abs(config.speakerLiveMinimumChunkSeconds - 1.5) < 0.000_001)
        #expect(config.speakerLiveCandidateSegments == 3)
        #expect(abs(config.speakerLiveCandidateSeconds - 8) < 0.000_001)
        #expect(abs(config.speakerLiveGroupingSimilarity - 0.60) < 0.000_001)
    }

    @Test("Turning the speaker switches off survives a save and reload")
    func disabledSpeakerSwitchesRoundTrip() throws {
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false
        config.speakerAutoNamingEnabled = false
        config.speakerLiveNamesEnabled = false
        let restored = try JSONDecoder().decode(AppConfig.self, from: JSONEncoder().encode(config))
        #expect(!restored.speakerVoiceMemoryEnabled)
        #expect(!restored.speakerAutoNamingEnabled)
        #expect(!restored.speakerLiveNamesEnabled)
    }

    @Test("Voice cannot flip the three speaker switches")
    func speakerSwitchesRequireManualSettings() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("speaker-settings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let database = DictationStore(databaseURL: root.appendingPathComponent("speaker-settings.db"))
        try database.migrateIfNeeded()
        let store = makeTestConfigStore(supportDirectory: root)
        store.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: database, configStore: store)
        let definitions = controller.settingsDefinitions()
        for id in ["speaker_voice_memory", "speaker_auto_naming", "speaker_live_names"] {
            let setting = try #require(definitions.first { $0.id == id })
            #expect(setting.voiceRestriction != nil)
            #expect(setting.read(controller.config) == "on")
            let snapshot = setting.snapshot(config: controller.config)
            await #expect(throws: MuesliSettings.Failure.self) {
                _ = try await MuesliSettings.apply(.init(setting: id, value: "off"), settings: definitions,
                    snapshots: [snapshot], config: { controller.config }, persistedConfig: { store.load() })
            }
            #expect(setting.read(controller.config) == "on")
        }
    }

    @Test("Manual settings writes each speaker switch through to the saved config")
    func manualUIWritesEachSpeakerSwitchToSavedConfig() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("speaker-settings-manual-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let database = DictationStore(databaseURL: root.appendingPathComponent("speaker-settings.db"))
        try database.migrateIfNeeded()
        let store = makeTestConfigStore(supportDirectory: root)
        store.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: database, configStore: store)
        let switches: [(id: String, flag: WritableKeyPath<AppConfig, Bool>)] = [
            ("speaker_voice_memory", \.speakerVoiceMemoryEnabled),
            ("speaker_auto_naming", \.speakerAutoNamingEnabled),
            ("speaker_live_names", \.speakerLiveNamesEnabled),
        ]
        let definitions = controller.settingsDefinitions()
        for (id, flag) in switches {
            let definition = try #require(definitions.first { $0.id == id })
            // Both directions must reach the setter, so neither value can ride on the default.
            for value in ["on", "off"] {
                try await controller.applySetting(id, value: value)
                let expected = value == "on"
                #expect(controller.config[keyPath: flag] == expected)
                #expect(definition.read(controller.config) == value)
                let saved = store.load()
                #expect(saved[keyPath: flag] == expected)
                #expect(definition.read(saved) == value)
            }
        }
    }
}
