// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Recording Format Default Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Meeting recording format default")
struct MeetingRecordingFormatDefaultTests {
    @Test("A new config records WAV")
    func newConfigDefaultsToWAV() {
        #expect(AppConfig().resolvedMeetingRecordingFileFormat == .wav)
    }

    @Test("A config without the key decodes to WAV")
    func configWithoutTheKeyDecodesToWAV() throws {
        let config = try JSONDecoder().decode(AppConfig.self, from: Data("{}".utf8))
        #expect(config.resolvedMeetingRecordingFileFormat == .wav)
    }

    @Test("A stored M4A choice is kept")
    func storedM4AIsKept() throws {
        let config = try JSONDecoder().decode(
            AppConfig.self,
            from: Data(#"{"meeting_recording_file_format":"m4a"}"#.utf8)
        )
        #expect(config.resolvedMeetingRecordingFileFormat == .m4a)
        #expect(config.meetingRecordingFileFormat == "m4a")
    }

    @Test("A stored WAV choice is kept")
    func storedWAVIsKept() throws {
        let config = try JSONDecoder().decode(
            AppConfig.self,
            from: Data(#"{"meeting_recording_file_format":"wav"}"#.utf8)
        )
        #expect(config.resolvedMeetingRecordingFileFormat == .wav)
    }

    @Test("Encoding and decoding keeps the chosen format")
    func roundTripKeepsAChoice() throws {
        var config = AppConfig()
        config.meetingRecordingFileFormat = MeetingRecordingFileFormat.m4a.rawValue

        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
        #expect(decoded.resolvedMeetingRecordingFileFormat == .m4a)
    }
}
