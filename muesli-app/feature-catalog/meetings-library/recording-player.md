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

The player shows a round play button, a waveform and a readout of the current position against the full duration. The button carries `play.fill` while the audio rests and `pause.fill` while it runs.

Playback runs through `AVAudioPlayer`. A timer keeps the readout and the playhead in step. When the audio reaches its end the next press starts again from the beginning.

Dragging on the waveform seeks. `RecordingWaveformView` reads the drag position and calls the seek handler with the fraction of the width. The peaks come from `RecordingWaveformData`. `RecordingWaveformCache` keeps them in a cache file under the support folder so a later open reuses them. A file that cannot be read shows "Recording unavailable".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-recording-player-view.swift` | Handler | line 325: MeetingRecordingPlayerView runs the transport, the waveform and the time readout |
| `native/muesli-native/sources/muesli-native-app/meeting-media-view.swift` | Handler | Places the player where the saved audio plays in the meeting media area |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks that `RecordingWaveformCacheFiles` drops the waveform cache with the saved recording |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/recording-player.md`
- Origin: upstream

Related references:
- [meeting-media.md](meeting-media.md) - Switches between the video and the audio of a meeting
- [meeting-detail.md](meeting-detail.md) - The meeting detail view that hosts the media area
