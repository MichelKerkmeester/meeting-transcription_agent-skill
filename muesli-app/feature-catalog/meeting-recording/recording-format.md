---
title: "Recording file format"
description: "The Recording format setting chooses the file type of the meeting recording that muesli saves to disk."
trigger_phrases:
  - "recording file format"
  - "meeting recording format"
  - "m4a or wav"
  - "saved meeting audio format"
version: 1.0.0.0
---

# Recording file format

## 1. OVERVIEW

The Recording format setting chooses the file type of the meeting recording that muesli saves to disk.

The person sets it in the "Meetings" pane of Settings, under the "Recording" group. The row appears only when "Save meeting recording" is not "Never".

---

## 2. HOW IT WORKS

`MeetingRecordingFileFormat` has the cases `m4a` and `wav`. The menu labels are "M4A (AAC, smaller)" and "WAV (lossless)".

The choice is stored in `meetingRecordingFileFormat` and read back as `resolvedMeetingRecordingFileFormat`. An unknown stored value falls back to `m4a`.

At stop, `persistTemporaryRecordingAsync` repairs the incremental WAV header and validates the file. It publishes the result into `meeting-recordings` under the support folder with a name built from the start time and the meeting title. For `m4a` the file is transcoded with `AVAssetExportPresetAppleM4A` and the temporary WAV is removed. For `wav` the repaired file is moved into place.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 54: MeetingRecordingFileFormat declares the saved audio formats |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | meetingRecordingFileFormat stores the choice and resolves the fallback |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | The recording_format definition exposes the format menu |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | The "Recording format" row renders the menu |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | The stop path passes the resolved format to the writer |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-recording-writer-tests.swift` | Automated test | Checks that a WAV publication repairs the header and keeps invalid sources |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the stored format and the resolved fallback |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/recording-format.md`
- Origin: upstream

Related references:
- [recording-save-policy.md](recording-save-policy.md) - Save the meeting recording
- [discard-recording.md](discard-recording.md) - Discard a recording
