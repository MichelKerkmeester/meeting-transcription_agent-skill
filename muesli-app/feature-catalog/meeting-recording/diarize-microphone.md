---
title: "Identify in-room speakers"
description: "With the option on, a meeting recording diarizes the microphone track so the transcript can name each person in the room."
trigger_phrases:
  - "identify in-room speakers"
  - "diarize the microphone"
  - "local speaker labels"
  - "in-person meeting speakers"
version: 1.0.0.0
---

# Identify in-room speakers

## 1. OVERVIEW

With the option on, a meeting recording diarizes the microphone track so the transcript can name each person in the room.

The user turns it on with the "Identify in-room speakers" toggle in Settings. It applies to meetings that record the microphone while several people sit in the same room.

---

## 2. HOW IT WORKS

The toggle is declared as `diarize_microphone` and writes `diarizeMicrophoneAudio`. When the flag is set, `setupMicDiarizationRecorderIfNeeded` opens a `PCMChunkRecorder` for a whole-meeting copy of the cleaned microphone audio, and `appendCleanedMicSamplesOnQueue` appends every cleaned block to it. When the flag is off, no such track exists.

After capture stops and the chunks are transcribed, a session with that track reports the `diarizingSpeakers` stage, which the status item shows as "Identifying Speakers". `diarizeRecordedAudio` reads the track window by window through `RecordedAudioDiarizationSession` and returns the `TimedSpeakerSegment` values. The session keeps the result as `micDiarizationSegments` and passes it into the transcript reconciliation.

A failed diarization run keeps the single microphone speaker and writes the reason to stderr. The same happens when the diarizer is unavailable, because `diarizeRecordedAudio` throws `DiarizerError` in that case. When several voices remain, `TranscriptFormatter` labels the microphone lines "Local speaker 1" and onward. The meeting diagnostics record the segment count, the speaker counts and the error when the flag is on.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2354: diarizeMicrophoneAudio holds the setting and is decoded from `diarize_microphone_audio` |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | line 188: settingsDefinitions declares the "Identify in-room speakers" toggle |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | line 1347: setupMicDiarizationRecorderIfNeeded opens the whole-meeting microphone track |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | line 1661: diarizeRecordedAudio runs the diarizer over a recorded file and returns the speaker segments |
| `native/muesli-native/sources/muesli-native-app/meeting-recording-transcriber.swift` | Shared | line 177: RecordedAudioDiarizationSession feeds the diarizer one audio window at a time |
| `native/muesli-native/sources/muesli-native-app/pcm-chunk-recorder.swift` | Shared | line 7: PCMChunkRecorder writes the whole-meeting microphone track to disk |
| `native/muesli-native/sources/muesli-native-app/transcript-formatter.swift` | Shared | Puts the "Local speaker" labels on the microphone lines |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-microphone-delivery-tests.swift` | Automated test | Turns `diarizeMicrophoneAudio` on and reads `testingMicDiarizationFileURL` while capture runs |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default of `diarizeMicrophoneAudio` and its round trip through the stored key |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/diarize-microphone.md`
- Origin: upstream

Related references:
- [speaker-labels.md](speaker-labels.md) - Speaker labels
- [meeting-microphone.md](meeting-microphone.md) - Meeting microphone capture
