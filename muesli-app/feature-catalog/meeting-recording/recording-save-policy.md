---
title: "Save the meeting recording"
description: "The Save meeting recordings setting decides whether the audio of a meeting is dropped, kept without a question or kept after an answer."
trigger_phrases:
  - "save the meeting recording"
  - "save meeting recordings setting"
  - "keep meeting audio"
  - "discard meeting audio"
version: 1.0.0.0
---

# Save the meeting recording

## 1. OVERVIEW

The Save meeting recordings setting decides whether the audio of a meeting is dropped, kept without a question or kept after an answer.

The user meets it in Settings as the "Save meeting recordings" menu and at the end of a meeting as the alert "Keep meeting audio?".

---

## 2. HOW IT WORKS

`meetingRecordingSavePolicy` holds the choice and starts as `.never`. The setting offers "Never", "Ask every time" and "Always". With `.never`, `setupRetainedRecordingWriterIfNeeded` returns before it opens a writer, so no audio track exists. With `.always` or `.prompt`, the session opens a `MeetingRecordingWriter` and writes the cleaned microphone audio and the system audio into a temporary file while the meeting runs.

When the session stops, `shouldRetainMeetingRecording` turns the policy and the state of that file into an answer. `.never` keeps nothing. `.always` keeps the file. `.prompt` calls `promptToSaveMeetingRecording`, which shows the alert "Keep meeting audio?" with the buttons "Keep Audio" and "Don't Keep Audio" and returns the first button as a keep. When the meeting has a screen recording, `.prompt` keeps the audio without the alert. The alert says that the notes and the transcript are saved either way. When no window is free for the alert, the recording is kept and a line goes to stderr.

A keep answer reaches `persistTemporaryRecordingAsync`. That function checks the temporary file, writes the final file into `meeting-recordings` inside the support folder, and names it from the start time and the meeting title. The extension follows `resolvedMeetingRecordingFileFormat`, the value of the "Meeting recording format" setting. The saved path is attached to the meeting. A discard answer removes the temporary file.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2371: meetingRecordingSavePolicy stores the choice and defaults to never |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | line 188: settingsDefinitions declares the "Save meeting recordings" menu |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10501: shouldRetainMeetingRecording maps the policy and the file state to a keep or discard answer |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | line 1396: setupRetainedRecordingWriterIfNeeded opens the retained track only when the policy is not never |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 242: persistTemporaryRecordingAsync validates the temporary audio and writes the recording file |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Calls `shouldRetainMeetingRecording` for the `prompt` and `never` policies and sets `meetingRecordingSavePolicy` before a stop |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default of `meetingRecordingSavePolicy` and its round trip through the stored config |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/recording-save-policy.md`
- Origin: upstream

Related references:
- [recording-format.md](recording-format.md) - Recording file format
- [discard-recording.md](discard-recording.md) - Discard a recording
