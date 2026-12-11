// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Neutral Accent Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

// The accent picker once saved one of six preset hexes, or the legacy adaptive value, under
// one key. Each fixture is written the way an installed build from that era left it behind.
private let savedAccentHexes = ["2563eb", "ef4444", "f59e0b", "10b981", "8b5cf6", "ec4899", "1e1e2e"]

private func accentConfigFixture(_ hex: String) -> String {
    """
    {
      "recording_color_hex": "\(hex)",
      "user_name": "Ada Lovelace",
      "sound_enabled": false
    }
    """
}

// Neither setting says anything about color, and both differ from their defaults, so the
// values prove an old file keeps everything the person actually chose.
private let preservedUserName = "Ada Lovelace"
private let preservedSoundEnabled = false

// A build without the picker must never write the key again: a future build would read it
// back as an accent the person can no longer see or change.
private let removedAccentKey = "recording_color_hex"

@MainActor
@Suite("MuesliNeutralAccent", .serialized)
struct MuesliNeutralAccentTests {

    @Test("a config that names an accent preset loads and writes back without the accent key",
          arguments: savedAccentHexes)
    func savedPresetLoadsAndWritesBackWithoutAccentKey(_ hex: String) throws {
        let config = try JSONDecoder().decode(AppConfig.self, from: Data(accentConfigFixture(hex).utf8))
        #expect(config.userName == preservedUserName)
        #expect(config.soundEnabled == preservedSoundEnabled)
        let written = try jsonObject(config)
        #expect(written[removedAccentKey] == nil, "\(hex) is still written back")
    }

    @Test("an old config file with a preset loads through the config store and saves without it")
    func savedPresetFileLoadsThroughTheConfigStore() throws {
        let supportDirectory = try scratchDirectory()
        defer { try? FileManager.default.removeItem(at: supportDirectory) }
        let configStore = makeTestConfigStore(supportDirectory: supportDirectory)
        try Data(accentConfigFixture("ec4899").utf8).write(to: configStore.configPath())

        let loaded = configStore.load()
        #expect(loaded.userName == preservedUserName)
        #expect(loaded.soundEnabled == preservedSoundEnabled)
        #expect(configStore.save(loaded))
        let data = try Data(contentsOf: configStore.configPath())
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json[removedAccentKey] == nil, "the accent key survived a save")
    }

    @Test("no setting offers an accent color, and applying one changes nothing")
    func noAccentSetting() async throws {
        let supportDirectory = try scratchDirectory()
        defer { try? FileManager.default.removeItem(at: supportDirectory) }
        let (controller, configStore) = try makeController(supportDirectory: supportDirectory)

        #expect(!controller.settingsDefinitions().contains { $0.id == "accent_color" })
        for hex in savedAccentHexes {
            // The setting is gone, so this throws; either way nothing may write the key back.
            _ = try? await controller.applySetting("accent_color", value: hex)
            #expect(try jsonObject(controller.config)[removedAccentKey] == nil)
            #expect(try jsonObject(configStore.load())[removedAccentKey] == nil)
        }
    }

    @Test("the accent is Raycast's neutral Mist fill with an Iron label")
    func accentIsNeutral() {
        let values = MuesliTheme.accentPalette.values
        #expect(values.fill == 0xE6E6E6)
        #expect(values.onFill == 0x454647)
        #expect(MuesliContrast.ratio(values.onFill, values.fill) >= 4.5)
        for opacity in [MuesliTheme.accentShadeHover, MuesliTheme.accentShadePressed] {
            let shaded = MuesliContrast.composite(values.stateShade, opacity: opacity, over: values.fill)
            #expect(MuesliContrast.ratio(values.onFill, shaded) >= 4.5, "label on a shaded fill at \(opacity)")
        }
        // Selection, links, focus and switches are all drawn from these, so each must be gray.
        for (role, hex) in [("fill", values.fill), ("text", values.text), ("toggle", MuesliTheme.toggleAccentHex),
                            ("join", MuesliTheme.joinActionHex), ("join menu", MuesliTheme.joinActionSecondaryHex)] {
            #expect(Self.isAchromatic(hex), "\(role) \(String(format: "%06X", hex)) carries a hue")
        }
    }

    @Test("a switch that is on reads against the off track and its white knob")
    func toggleAccentReads() {
        let on = MuesliTheme.toggleAccentHex
        for surface in MuesliTheme.textSurfaceHexes() {
            #expect(MuesliContrast.ratio(on, surface) >= 3, "switch on \(String(format: "%06X", surface))")
        }
        #expect(MuesliContrast.ratio(0xFFFFFF, on) >= 2, "the knob disappears into the track")
    }

    // MARK: - Helpers

    private static func isAchromatic(_ hex: Int) -> Bool {
        let r = (hex >> 16) & 0xFF, g = (hex >> 8) & 0xFF, b = hex & 0xFF
        return max(r, g, b) - min(r, g, b) <= 2
    }

    private func scratchDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-neutral-accent-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Builds a controller against a scratch database, the same wiring the app uses.
    private func makeController(supportDirectory: URL) throws -> (MuesliController, ConfigStore) {
        _ = NSApplication.shared
        let dictationStore = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try dictationStore.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: supportDirectory)
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: supportDirectory, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: dictationStore,
            configStore: configStore
        )
        return (controller, configStore)
    }

    private func jsonObject(_ config: AppConfig) throws -> [String: Any] {
        let data = try JSONEncoder().encode(config)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}
