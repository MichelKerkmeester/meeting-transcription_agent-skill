---
title: "Recording file format"
description: "The Recording format setting chooses the file type of the meeting recording that muesli saves to disk, and the default WAV keeps the microphone and the system audio on separate channels."
trigger_phrases:
  - "recording file format"
  - "meeting recording format"
  - "m4a or wav"
  - "saved meeting audio format"
version: 1.0.0.0
---

# Recording file format

## 1. OVERVIEW

The Recording format setting chooses the file type of the meeting recording that muesli saves to disk. In this fork the default is WAV (lossless), and a saved recording keeps the microphone and the system audio on separate channels. M4A still takes less space.

The person sets it in the "Meetings" pane of Settings, under the "Recording" group. The row appears only when "Save meeting recording" is not "Never".

---

## 2. HOW IT WORKS

`MeetingRecordingFileFormat` has the cases `m4a` and `wav`. The menu labels are "M4A (AAC, smaller)" and "WAV (lossless)".

The choice is stored in `meetingRecordingFileFormat` and read back as `resolvedMeetingRecordingFileFormat`. A new config saves `wav`, and an unknown stored value falls back to `wav`. A config that stores `m4a` keeps it.

While a meeting runs, `MeetingRecordingWriter(channels: 2)` in `meeting-session.swift` writes the microphone to channel 0 and the system audio to channel 1. `writeMixedSamples` interleaves the two sides instead of averaging them. The feedback-capture narration writer keeps one channel, because it calls the default init.

`WavWriter.header(dataSize:channels:)` writes the channel count into the format chunk. `repairIncrementalWAV` reads that count, cuts the file to whole frames of two bytes per channel and rewrites the header.

At stop, `persistTemporaryRecordingAsync` repairs the incremental WAV header and validates the file. It publishes the result into `meeting-recordings` under the support folder with a name built from the start time and the meeting title. For `wav` the repaired file moves into place. For `m4a` the file is transcoded with `transcodeWAVToM4AAsync`. `applicableAACBitRates` asks the encoder for the rates it accepts, and `aacBitRate` asks for 64 kbps per channel and takes the highest listed rate at or below it. At 16 kHz the encoder tops out at 48 kbps per channel, so a two-channel file gets 96 kbps. If the explicit encode fails, the export falls back to the `AVAssetExportPresetAppleM4A` preset and removes the temporary WAV once a file is written.

An older one-channel recording still transcribes. `RecordingAudioWindowReader` writes mono chunks and averages all channels or narrows to a chosen one. `DiarizationPCMWindowReader` averages or picks a channel before it resamples. In headphones a two-channel recording plays the microphone on the left and the system audio on the right.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 55: MeetingRecordingFileFormat declares the saved audio formats |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 77: resolved falls back to WAV for an unknown value |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 242: persistTemporaryRecordingAsync repairs the WAV and writes the chosen format |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 300: writeMixedSamples interleaves the microphone and the system side for two channels |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 369: targetAACBitRatePerChannel asks for 64 kbps per channel |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-writer.swift` | Shared | line 447: transcodeWAVToM4AAsync falls back to the preset export |
| `native/muesli-native/sources/muesli-native-app/wav-writer.swift` | Shared | line 11: header writes the channel count into the format chunk |
| `native/muesli-native/sources/muesli-native-app/wav-writer.swift` | Shared | line 39: repairIncrementalWAV keeps whole frames of the declared channels |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | line 1403: MeetingRecordingWriter opens the retained writer with two channels |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-transcriber.swift` | Shared | line 15: RecordingAudioWindowReader writes mono chunks from a stereo or mono file |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-transcriber.swift` | Shared | line 151: DiarizationPCMWindowReader averages or picks a channel before resampling |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2338: meetingRecordingFileFormat stores the choice and defaults to wav |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 3100: resolvedMeetingRecordingFileFormat resolves the stored value |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | line 664: recording_format exposes the format menu |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 3460: settingsRow renders the "Recording format" menu |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10466: persistTemporaryRecordingAsync receives the resolved format on the stop path |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/wav-writer-channel-tests.swift` | Automated test | Checks the stereo header and that repair keeps only whole stereo frames |
| `native/muesli-native/tests/muesli-tests/meeting-recording-stereo-writer-tests.swift` | Automated test | Checks the interleave, the pause padding, the mono average and the stereo file |
| `native/muesli-native/tests/muesli-tests/meeting-recording-aac-bitrate-tests.swift` | Automated test | Checks the chosen AAC rates and the two-channel M4A |
| `native/muesli-native/tests/muesli-tests/meeting-recording-format-default-tests.swift` | Automated test | Checks the WAV default, a stored M4A choice and the round trip |
| `native/muesli-native/tests/muesli-tests/meeting-recording-channel-tests.swift` | Automated test | Checks the mono chunk reader and the diarization reader for a chosen channel |
| `native/muesli-native/tests/muesli-tests/meeting-recording-writer-tests.swift` | Automated test | Checks that a WAV publication repairs the header and keeps invalid sources |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the stored format and the resolved fallback |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/recording-format.md`
- Origin: fork-changed (two-channel-recording)

Related references:
- [recording-save-policy.md](recording-save-policy.md) - Save the meeting recording
- [discard-recording.md](discard-recording.md) - Discard a recording
- [../meetings-library/re-transcription.md](../meetings-library/re-transcription.md) - Re-transcribe a recording reads a saved two-channel file
