// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Print
// ───────────────────────────────────────────────────────────────
import Foundation

/// One voice print per raw diarizer speaker: the mean embedding, the speech it
/// came from and the longest stretch of that speech. It lives in core so the
/// review of older meetings runs the same way in the app and in the CLI.
public struct SpeakerPrint: Sendable, Equatable {
    public var embedding: [Float]
    public var speechSeconds: Double
    public var longestStart: Double
    public var longestEnd: Double

    public init(embedding: [Float], speechSeconds: Double, longestStart: Double, longestEnd: Double) {
        self.embedding = embedding
        self.speechSeconds = speechSeconds
        self.longestStart = longestStart
        self.longestEnd = longestEnd
    }
}
