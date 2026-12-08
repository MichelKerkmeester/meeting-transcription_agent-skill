---
title: "Meeting video playback"
description: "The meeting media area plays the screen recordings captured for a meeting and offers the controls that start, pause or stop a capture."
trigger_phrases:
  - "meeting video playback"
  - "play a screen recording"
  - "meeting media"
  - "record screen for a meeting"
version: 1.0.0.0
---

# Meeting video playback

## 1. OVERVIEW

The meeting media area plays the screen recordings captured for a meeting and offers the controls that start, pause or stop a capture.

A user meets it in the meeting detail, above the notes and the transcript.

---

## 2. HOW IT WORKS

The area shows "Recording screen" or "Screen paused" while the visual memory records the open meeting, next to the buttons "Resume screen" or "Pause screen" and "Stop screen". When the active meeting has no capture, it offers "Record Screen…" and states "Screen capture starts only after confirmation". Under the compact quick notes header of a meeting in progress the area leaves that offer out, and the "Details" popover of that header holds "Record Screen…" while the meeting records without a capture. A missing screen permission adds a "Review permissions" button.

`MeetingMediaView` collects the clips that `VisualMemoryController` holds for the meeting and lists them in a "Recording" picker as "Part 1 · time" and so on when more than one clip exists. The chosen clip plays in `MeetingVideoPlayerView`, which hosts an `AVPlayerView` with inline controls. A file that is gone shows "Screen recording unavailable".

When the meeting also keeps a separate audio file, a "Media" picker switches between "Video" and "Audio". The "Audio" side shows the saved recording instead of a clip.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-media-view.swift` | Handler | line 8: MeetingMediaView shows the capture controls, the clip picker and the video player |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Shared | Holds the captured clips, the capture state and the file URL of a clip |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | `VisualMemoryItem` with its `meetingVideo` kind |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `startMeetingScreenRecording`, `stopMeetingScreenRecording` and `toggleMeetingScreenPause` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-video-store-tests.swift` | Automated test | Saves and reads back a `VisualMemoryItem` of the `meetingVideo` kind |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-media.md`
- Origin: upstream

Related references:
- [recording-player.md](recording-player.md) - Plays the saved audio that the "Audio" mode shows
- [meeting-detail.md](meeting-detail.md) - The meeting detail view that hosts the media area
