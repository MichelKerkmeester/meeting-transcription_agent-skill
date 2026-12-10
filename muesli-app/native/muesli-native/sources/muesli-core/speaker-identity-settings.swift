// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Settings
// ───────────────────────────────────────────────────────────────
import Foundation

/// The speaker settings the matcher services read, apart from the app's whole
/// configuration. The app builds it from its config and the CLI reads the same
/// named keys from the config file, so both apply one set of floors.
public struct SpeakerIdentitySettings: Sendable, Equatable {
    public var voiceMemoryEnabled: Bool
    public var autoNamingEnabled: Bool
    public var thresholds: SpeakerVoiceprintMatcher.Thresholds

    public init(
        voiceMemoryEnabled: Bool = true,
        autoNamingEnabled: Bool = true,
        thresholds: SpeakerVoiceprintMatcher.Thresholds = SpeakerVoiceprintMatcher.Thresholds()
    ) {
        self.voiceMemoryEnabled = voiceMemoryEnabled
        self.autoNamingEnabled = autoNamingEnabled
        self.thresholds = thresholds
    }

    /// Reads only the named speaker keys of `config.json`. A missing file, a
    /// malformed file or a missing key leaves the app's default for that value,
    /// as the app itself does. No other key of the file is decoded.
    public static func load(supportDirectory: URL) -> SpeakerIdentitySettings {
        let url = supportDirectory.appendingPathComponent("config.json")
        guard let data = try? Data(contentsOf: url),
              let keys = try? JSONDecoder().decode(Keys.self, from: data) else {
            return SpeakerIdentitySettings()
        }
        let defaults = SpeakerVoiceprintMatcher.Thresholds()
        return SpeakerIdentitySettings(
            voiceMemoryEnabled: keys.voiceMemory ?? true,
            autoNamingEnabled: keys.autoNaming ?? true,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(
                suggestSimilarity: keys.suggestSimilarity.map(Float.init) ?? defaults.suggestSimilarity,
                autoSimilarity: keys.autoSimilarity.map(Float.init) ?? defaults.autoSimilarity,
                margin: keys.margin.map(Float.init) ?? defaults.margin,
                minimumSuggestSeconds: keys.minimumSuggestSeconds ?? defaults.minimumSuggestSeconds,
                minimumTeachSeconds: keys.minimumTeachSeconds ?? defaults.minimumTeachSeconds
            )
        )
    }

    private struct Keys: Decodable {
        let voiceMemory: Bool?
        let autoNaming: Bool?
        let suggestSimilarity: Double?
        let autoSimilarity: Double?
        let margin: Double?
        let minimumSuggestSeconds: Double?
        let minimumTeachSeconds: Double?

        enum CodingKeys: String, CodingKey {
            case voiceMemory = "speaker_voice_memory_enabled"
            case autoNaming = "speaker_auto_naming_enabled"
            case suggestSimilarity = "speaker_suggest_similarity"
            case autoSimilarity = "speaker_auto_name_similarity"
            case margin = "speaker_match_margin"
            case minimumSuggestSeconds = "speaker_minimum_suggest_seconds"
            case minimumTeachSeconds = "speaker_minimum_teach_seconds"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            voiceMemory = try? c.decode(Bool.self, forKey: .voiceMemory)
            autoNaming = try? c.decode(Bool.self, forKey: .autoNaming)
            suggestSimilarity = try? c.decode(Double.self, forKey: .suggestSimilarity)
            autoSimilarity = try? c.decode(Double.self, forKey: .autoSimilarity)
            margin = try? c.decode(Double.self, forKey: .margin)
            minimumSuggestSeconds = try? c.decode(Double.self, forKey: .minimumSuggestSeconds)
            minimumTeachSeconds = try? c.decode(Double.self, forKey: .minimumTeachSeconds)
        }
    }
}
