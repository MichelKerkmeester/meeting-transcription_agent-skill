---
title: "Recording player"
description: "The recording player plays the saved audio of a meeting and draws its waveform so the user can drag to another point."
trigger_phrases:
  - "recording player"
  - "play a meeting recording"
  - "recording waveform"
  - "seek in a recording"
version: 1.0.0.0
---

# Recording player

## 1. OVERVIEW

The recording player plays the saved audio of a meeting and draws its waveform so the user can drag to another point.

A user meets it in the media area of a meeting, where the saved audio plays when there is no screen clip or when the "Media" picker stands on "Audio".

---

## 2. HOW IT WORKS

The player is one raised row in the list style: a key-cap play button, a waveform and a readout of the current position against the full duration. The button carries `play.fill` while the audio rests and `pause.fill` while it runs.

Playback runs through `AVAudioPlayer`. A timer keeps the readout and the playhead in step. When the audio reaches its end the next press starts again from the beginning.

Dragging on the waveform seeks. `RecordingWaveformView` reads the drag position and calls the seek handler with the fraction of the width. The peaks come from `RecordingWaveformData`. `RecordingWaveformCache` keeps them in a cache file under the support folder so a later open reuses them. A file that cannot be read shows "Recording unavailable".

Beside the play button sit a back button and a forward button that move the recording 15 seconds at a time, and a speed menu that offers 1x, 1.25x, 1.5x and 2x. The menu shows the speed in force as its own label, and `MeetingPlaybackModel.rateLabel` drops the decimal of a whole speed.

`MeetingPlaybackModel` holds the one player of the open recording, so every surface that shows that recording drives the same sound. A `space` key cap at the end of the row says that a press on Space plays or pauses while the player is on screen. "Play or pause recording" (Option-Command-P) in the Command-K panel does the same. Space plays or pauses while the player is on screen and the recording is loaded, and the key stays with the text when a text view holds the keyboard focus, so a space typed into a note never moves the audio.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-recording-player-view.swift` | Handler | line 328: MeetingRecordingPlayerView runs the transport, the waveform and the time readout |
| `native/muesli-native/sources/muesli-native-app/meeting-media-view.swift` | Handler | Places the player where the saved audio plays in the meeting media area |
| `native/muesli-native/sources/muesli-native-app/meeting-playback-model.swift` | Shared | `MeetingPlaybackModel` keeps the player, the speed and the skip target of the open recording |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks that `RecordingWaveformCacheFiles` drops the waveform cache with the saved recording |
| `native/muesli-native/tests/muesli-tests/meeting-playback-model-tests.swift` | Automated test | Checks the skip bounds, the speed labels and the rule that Space belongs to a text view |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/recording-player.md`
- Origin: fork-changed (transcript-and-player-review)

Related references:
- [meeting-media.md](meeting-media.md) - Switches between the video and the audio of a meeting
- [meeting-detail.md](meeting-detail.md) - The meeting detail view that hosts the media area
