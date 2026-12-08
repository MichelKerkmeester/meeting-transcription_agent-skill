---
title: "Pause media during dictation"
description: "Pause media during dictation pauses media that is already playing on the speakers when a dictation starts and resumes it when the dictation ends."
trigger_phrases:
  - "pause media during dictation"
  - "pause music while dictating"
  - "media playback pause"
  - "resume media after dictation"
version: 1.0.0.0
---

# Pause media during dictation

## 1. OVERVIEW

Pause media during dictation pauses media that is already playing on the speakers when a dictation starts and resumes it when the dictation ends.

The user meets it in Settings, and it acts when music or a video plays while muesli records a dictation.

---

## 2. HOW IT WORKS

Settings lists "Pause media during dictation", which writes `pauseMediaDuringDictation`. `beginDictationMediaPause` on `MediaPlaybackController` returns at once when that value is off and when the current output route is not `speakerLike`.

The controller asks `nowPlayingPlaybackState` on `MediaPlaybackClient` before it touches playback. It sends a toggle only when the answer is the `playing` case of `MediaPlaybackState`. The `notPlaying` and `unknown` cases send nothing, because the media key is a blind global toggle and would start paused media. `restoreDictationMediaPause` asks again and sends the toggle back unless something is playing again, so media resumes after the dictation. A dictation that starts while a restore is still being checked keeps the media paused and takes over the restore.

`SystemMediaPlaybackClient` posts a system-defined key event with key code 16 to the HID event tap. `NowPlayingMediaRemoteClient` loads MediaRemote with `dlopen` and calls `MRMediaRemoteGetNowPlayingApplicationIsPlaying`. When the symbol is missing, or when the reply misses `queryTimeout`, the state is `unknown`. On that answer the controller starts no pause, and a restore still sends the toggle. `waitForIdle` waits for the private queue to drain.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/media-playback-controller.swift` | Shared | line 45: MediaPlaybackController decides when to toggle playback and how to restore it |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `pause_media` toggle writes `pauseMediaDuringDictation` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/media-playback-controller-tests.swift` | Automated test | Drives `beginDictationMediaPause` and `restoreDictationMediaPause` with a fake client for the playing, paused, unknown and headphone cases |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/pause-media-during-dictation.md`
- Origin: upstream

Related references:
- [mute-system-audio.md](mute-system-audio.md) - Mute system audio while dictating
- [dictation-hotkey.md](dictation-hotkey.md) - Dictation hotkey
