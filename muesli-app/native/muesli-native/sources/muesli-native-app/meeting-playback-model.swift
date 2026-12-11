// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Playback Model
// ───────────────────────────────────────────────────────────────
import AppKit
import AVFoundation
import Combine

/// One recording's transport state, shared so any surface showing that recording drives the
/// same player. The view holds no player of its own, which lets a transcript line seek the
/// player it is displayed beside.
@MainActor
final class MeetingPlaybackModel: ObservableObject {
    /// The speeds offered in the menu, in the order they are offered.
    static let rates: [Float] = [1, 1.25, 1.5, 2]

    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var rate: Float = 1
    @Published private(set) var isLoaded = false

    private var player: AVAudioPlayer?

    /// Clamps a jump so neither end of the recording can be overshot. A recording of unknown
    /// length has no reachable position yet, so every jump lands at its start.
    static func skipTarget(current: TimeInterval, delta: TimeInterval, duration: TimeInterval) -> TimeInterval {
        min(max(current + delta, 0), max(duration, 0))
    }

    /// Reads a speed the way a listener says it: whole speeds drop the decimal, so 1.0 is "1x"
    /// rather than "1.00x", and a fractional speed keeps only the digits it needs.
    static func rateLabel(_ rate: Float) -> String {
        String(format: "%g", Double(rate)) + "x"
    }

    /// Space is a character before it is a transport key. AppKit routes typing through a text
    /// view, including the field editor behind every text field, so a text first responder
    /// means the keystroke belongs to that editor.
    static func spaceTogglesPlayback(firstResponder: NSResponder?) -> Bool {
        !(firstResponder is NSTextView)
    }

    func load(url: URL) throws {
        player?.stop()
        let loaded = try AVAudioPlayer(contentsOf: url)
        // A player ignores rate changes until rate support is switched on, and it captures that
        // switch when it prepares, so the flag is set first and the speed applied after.
        loaded.enableRate = true
        loaded.prepareToPlay()
        loaded.rate = rate
        player = loaded
        duration = loaded.duration
        currentTime = 0
        isPlaying = false
        isLoaded = true
    }

    /// Releasing the player is what lets the file close when the player leaves the screen.
    /// The chosen speed survives, because it is the listener's preference for the next one.
    func unload() {
        player?.stop()
        player = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        isLoaded = false
    }

    func toggle() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            // Pressing play at the end replays from the start rather than doing nothing.
            if player.currentTime >= max(player.duration - 0.1, 0) {
                player.currentTime = 0
            }
            player.play()
            isPlaying = true
        }
        currentTime = player.currentTime
    }

    func skip(by delta: TimeInterval) {
        guard let player else { return }
        let target = Self.skipTarget(current: player.currentTime, delta: delta, duration: player.duration)
        player.currentTime = target
        currentTime = target
    }

    func seek(toFraction fraction: CGFloat) {
        guard let player else { return }
        let clamped = min(max(fraction, 0), 1)
        player.currentTime = player.duration * Double(clamped)
        currentTime = player.currentTime
    }

    func seek(toTime time: TimeInterval) {
        guard let player else { return }
        let target = Self.skipTarget(current: time, delta: 0, duration: player.duration)
        player.currentTime = target
        currentTime = target
    }

    /// Stores the speed even before a recording is loaded, so a speed picked in the menu is
    /// already in force when playback starts.
    func setRate(_ value: Float) {
        rate = value
        player?.rate = value
    }

    /// Samples the player between infrequent UI updates. Reaching the end is the one case the
    /// player cannot report through a delegate here, so the rewind to the start happens here.
    func tick() {
        guard let player else { return }
        currentTime = player.currentTime
        if !player.isPlaying, isPlaying {
            isPlaying = false
            if player.currentTime >= max(player.duration - 0.1, 0) {
                currentTime = 0
                player.currentTime = 0
            }
        }
    }
}
