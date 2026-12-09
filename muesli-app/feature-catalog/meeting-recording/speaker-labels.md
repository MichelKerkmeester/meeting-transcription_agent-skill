---
title: "Speaker labels"
description: "The meeting transcript puts a speaker label at the start of every line so a reader can tell who spoke."
trigger_phrases:
  - "speaker labels"
  - "who spoke in the transcript"
  - "speaker attribution"
  - "local speaker label"
version: 1.0.0.0
---

# Speaker labels

## 1. OVERVIEW

The meeting transcript puts a speaker label at the start of every line so a reader can tell who spoke.

A user reads the labels in the transcript of a meeting. The labels come from the diarizer that runs on the captured audio.

---

## 2. HOW IT WORKS

`TranscriptFormatter` builds a label map from the diarization segments in first-appearance order with the prefix "Speaker", so the voices of the call read "Speaker 1" and "Speaker 2". A system audio segment with no diarization to match takes the label "Others", or the label of the only speaker when the map holds one. Microphone segments take the label "You" unless `SpeakerAttribution.localDiarization` finds more than one significant in-room voice. In that case the microphone labels use the prefix "Local speaker" and read "Local speaker 1" and "Local speaker 2". Each transcript line carries the time of day and the speaker label before the text. The meeting screen reads those lines through `TranscriptChatMessage` and turns a generic label into a `MeetingSpeakerLabelMenu`, which shows the name assigned to the label and offers "Who is this…". The stored transcript keeps its "Speaker 1" and "Local speaker 1" labels, and the assigned names appear on copy, on export and in the raw-transcript notes.

`SpeakerAttribution.speakerID` matches a recognized segment to the diarized speaker with the largest total time overlap. When the segment overlaps no diarized speech, the nearest diarized speaker counts if the gap is within `nearestSpeakerMaxGapSeconds`. `significantSpeakerIDs` keeps only the voices that spoke at least `minimumLocalSpeakerSeconds`, so a brief remark does not split the microphone channel into speakers. `TranscriptReconciler` asks the same question before it merges microphone turns, so turns from two local speakers stay on separate lines.

`TranscriptFormatter` also has a conservative mode. In that mode a segment that spans several diarized speakers takes the label "Multiple speakers", and a segment with no match takes "Unknown speaker". `AudioFileImportController` passes the conservative mode when it builds the transcript of an imported file.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/speaker-attribution.swift` | Shared | line 10: SpeakerAttribution matches a recognized segment to a diarized speaker and decides when the microphone channel holds several voices |
| `native/muesli-native/sources/muesli-native-app/transcript-formatter.swift` | Shared | line 10: TranscriptFormatter turns diarizer IDs into the labels written on each transcript line |
| `native/muesli-native/sources/muesli-native-app/transcript-reconciler.swift` | Shared | line 19: TranscriptReconciler keeps microphone turns apart when the local speaker changes |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2451: TranscriptChatMessage splits each stored line into the speaker and the text the meeting screen shows |
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Handler | line 341: MeetingSpeakerLabelMenu shows the name assigned to a label and offers the "Who is this…" menu |
| `native/muesli-native/sources/muesli-native-app/audio-file-import-controller.swift` | Handler | Passes the conservative attribution mode when it builds the transcript of an imported file |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-attribution-tests.swift` | Automated test | Names `SpeakerAttribution` in overlap, tie, nearest speaker and significant speaker checks |
| `native/muesli-native/tests/muesli-tests/transcript-formatter-tests.swift` | Automated test | Names `TranscriptFormatter` and checks the "Speaker 1", "You" and "Others" labels |
| `native/muesli-native/tests/muesli-tests/transcript-reconciler-tests.swift` | Automated test | Names `TranscriptReconciler` and checks that local speaker turns keep separate labels |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/speaker-labels.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [diarize-microphone.md](diarize-microphone.md) - Identify in-room speakers
- [audio-file-import.md](audio-file-import.md) - Import an audio file
- [name-a-speaker.md](../meetings-library/name-a-speaker.md) - Assign a person to a speaker label
