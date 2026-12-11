// ───────────────────────────────────────────────────────────────
// MODULE: WAV Writer Channel Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("WAV writer channels")
struct WavWriterChannelTests {

    @Test("stereo header declares two channels")
    func stereoHeaderDeclaresTwoChannels() {
        let stereo = WavWriter.header(dataSize: 400, channels: 2)
        #expect(readUInt16(stereo, at: 22) == 2)
        #expect(readUInt32(stereo, at: 28) == 64_000)
        #expect(readUInt16(stereo, at: 32) == 4)
        #expect(readUInt32(stereo, at: 40) == 400)

        let mono = WavWriter.header(dataSize: 400)
        #expect(readUInt16(mono, at: 22) == 1)
        #expect(readUInt32(mono, at: 28) == 32_000)
        #expect(readUInt16(mono, at: 32) == 2)
    }

    @Test("repair keeps only whole stereo frames")
    func repairKeepsWholeStereoFrames() throws {
        let url = makeTemporaryFile()
        defer { try? FileManager.default.removeItem(at: url) }
        var data = WavWriter.header(dataSize: 0, channels: 2)
        data.append(Data(repeating: 0x01, count: 64_003))
        try data.write(to: url)

        #expect(try WavWriter.repairIncrementalWAV(at: url) == 1000)

        let repaired = try Data(contentsOf: url)
        #expect(repaired.count == 44 + 64_000)
        #expect(readUInt16(repaired, at: 22) == 2)
        #expect(readUInt32(repaired, at: 40) == 64_000)
    }

    @Test("repair of a mono file is unchanged")
    func repairOfMonoFileIsUnchanged() throws {
        let url = makeTemporaryFile()
        defer { try? FileManager.default.removeItem(at: url) }
        var data = WavWriter.header(dataSize: 0)
        data.append(Data(repeating: 0x01, count: 32_001))
        try data.write(to: url)

        #expect(try WavWriter.repairIncrementalWAV(at: url) == 1000)

        let repaired = try Data(contentsOf: url)
        #expect(repaired.count == 44 + 32_000)
        #expect(readUInt16(repaired, at: 22) == 1)
    }

    private func makeTemporaryFile() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("wav-writer-channels-\(UUID().uuidString).wav")
    }

    private func readUInt16(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private func readUInt32(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
