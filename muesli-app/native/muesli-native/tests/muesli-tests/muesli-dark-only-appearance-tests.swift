// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Dark Only Appearance Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

// Light, System and Ultra Dark were once saved as three separate keys. These
// fixtures are written the way an installed build from that era left them behind,
// so decoding them proves an old file still opens now that Dark is the only theme.
private let lightConfigFixture = """
{
  "dark_mode": false,
  "follow_system_appearance": false,
  "ultra_dark_appearance": false,
  "user_name": "Ada Lovelace",
  "sound_enabled": false
}
"""

private let systemConfigFixture = """
{
  "dark_mode": false,
  "follow_system_appearance": true,
  "user_name": "Ada Lovelace",
  "sound_enabled": false
}
"""

private let ultraDarkConfigFixture = """
{
  "dark_mode": true,
  "ultra_dark_appearance": true,
  "user_name": "Ada Lovelace",
  "sound_enabled": false
}
"""

// Neither setting says anything about theme, and both differ from their defaults,
// so the values prove an old file keeps everything the person actually chose.
private let preservedUserName = "Ada Lovelace"
private let preservedSoundEnabled = false

// A Dark only build must never write these keys again, because a future build
// would read them back as a theme the person can no longer pick.
private let removedAppearanceKeys = [
    "dark_mode",
    "follow_system_appearance",
    "ultra_dark_appearance",
]

@MainActor
@Suite("MuesliDarkOnlyAppearance", .serialized)
struct MuesliDarkOnlyAppearanceTests {

    @Test(
        "a saved light, system or ultra dark config loads and writes back with no appearance keys",
        arguments: [lightConfigFixture, systemConfigFixture, ultraDarkConfigFixture]
    )
    func legacyConfigLoadsAndWritesBackWithoutAppearanceKeys(_ fixture: String) throws {
        // A key the app no longer knows is not corruption, so this decode must succeed.
        let config = try JSONDecoder().decode(AppConfig.self, from: Data(fixture.utf8))
        #expect(config.userName == preservedUserName)
        #expect(config.soundEnabled == preservedSoundEnabled)

        let written = try jsonObject(config)
        for key in removedAppearanceKeys {
            #expect(written[key] == nil, "\(key) is still written back")
        }
    }

    @Test("an old config file on disk loads through the config store and keeps other settings")
    func legacyConfigFileLoadsThroughTheConfigStore() throws {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dark-only-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: supportDirectory) }

        let configStore = makeTestConfigStore(supportDirectory: supportDirectory)
        try Data(ultraDarkConfigFixture.utf8).write(to: configStore.configPath())

        let loaded = configStore.load()
        #expect(loaded.userName == preservedUserName)
        #expect(loaded.soundEnabled == preservedSoundEnabled)

        // Saving is what rewrites the file, so this is the only place the removed
        // keys can disappear from what the person left on disk.
        #expect(configStore.save(loaded))
        let data = try Data(contentsOf: configStore.configPath())
        let written = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let json = try #require(written)
        for key in removedAppearanceKeys {
            #expect(json[key] == nil, "\(key) survived a save")
        }
    }

    @Test("no setting offers an appearance other than dark")
    func settingsOfferNoRemovedAppearanceChoice() throws {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dark-only-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: supportDirectory) }
        let (controller, _) = try makeController(supportDirectory: supportDirectory)

        // A choice offered to only one surface is still a choice someone can make,
        // so both the menu and the voice catalog must drop the removed values.
        // "system" is also a speech locale choice, so it only counts as an appearance
        // when it sits beside "dark" in one definition.
        for definition in controller.settingsDefinitions() {
            for source in [MuesliSettings.ApplySource.manualUI, .voice] {
                let ids = Set(definition.snapshot(config: controller.config, source: source).choices.map(\.id))
                #expect(!ids.contains("light"), "\(definition.id) still offers light")
                #expect(!ids.contains("ultra_dark"), "\(definition.id) still offers ultra dark")
                #expect(!(ids.contains("system") && ids.contains("dark")), "\(definition.id) still offers follow system")
            }
        }

        // Keeping a definition is only honest if Dark is its single choice, so a
        // leftover entry cannot quietly restore a picker with one working value.
        if let appearance = controller.settingsDefinitions().first(where: { $0.id == "appearance" }) {
            let manual = appearance.snapshot(config: controller.config, source: .manualUI)
            let voice = appearance.snapshot(config: controller.config, source: .voice)
            #expect(manual.choices.map(\.id) == ["dark"])
            #expect(voice.choices.map(\.id) == ["dark"])
        }
    }

    @Test("applying a removed appearance value changes nothing")
    func applyingRemovedAppearanceValueChangesNothing() async throws {
        let supportDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dark-only-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: supportDirectory) }
        let (controller, configStore) = try makeController(supportDirectory: supportDirectory)

        for value in ["light", "system", "ultra_dark"] {
            // The setting may already be gone, which throws. Either way no write
            // may put one of the removed keys back into the saved file.
            _ = try? await controller.applySetting("appearance", value: value)
            let live = try jsonObject(controller.config)
            let saved = try jsonObject(configStore.load())
            for key in removedAppearanceKeys {
                #expect(live[key] == nil, "applying \(value) put \(key) into the live config")
                #expect(saved[key] == nil, "applying \(value) put \(key) into config.json")
            }
        }
    }

    // MARK: - Helpers

    /// Builds a controller against a scratch database, which is the same wiring
    /// the app uses, so a definition is exercised exactly as a person sees it.
    private func makeController(supportDirectory: URL) throws -> (MuesliController, ConfigStore) {
        // AppKit must exist before a controller builds its window and menus.
        _ = NSApplication.shared
        let dictationStore = DictationStore(
            databaseURL: supportDirectory.appendingPathComponent("muesli.db")
        )
        try dictationStore.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: supportDirectory)
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: supportDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: dictationStore,
            configStore: configStore
        )
        return (controller, configStore)
    }

    /// Re-encodes a config and reads it as a JSON object, so a test can ask what
    /// keys the app would actually leave on disk for a future build to load.
    private func jsonObject(_ config: AppConfig) throws -> [String: Any] {
        let data = try JSONEncoder().encode(config)
        let object = try JSONSerialization.jsonObject(with: data)
        return try #require(object as? [String: Any])
    }
}
