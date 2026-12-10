---
title: "Voice memory"
description: "The app keeps one voice sample per speaker of a finished meeting in local tables so it can recognize those voices later."
trigger_phrases:
  - "voice memory"
  - "remember voices"
  - "keep voice samples per speaker"
  - "voice samples after a meeting"
version: 1.0.0.0
---

# Voice memory

## 1. OVERVIEW

The app keeps one voice sample per speaker of a finished meeting in local tables so it can recognize those voices later.

A user meets it in Settings on the "Meetings" pane, in the "Transcription" section, as the row "Remember voices" with the description "Keeps one voice sample per speaker on this Mac to recognize people later." The row shows a switch that starts on. A voice request answers with "Voice memory can only be changed manually in Settings."

---

## 2. HOW IT WORKS

### What gets a sample

Once the meeting row exists, `captureSpeakerIdentity` hands the diarized voices of the meeting to `SpeakerIdentityCapture.capture`. A voice becomes one sample only when the saved transcript shows its label. The system audio voices take the transcript labels "Speaker 1", "Speaker 2" and so on. An imported file stores its samples on the "mixed" route and labels them the same way. The microphone route stores a sample only when the room held several local voices, and those labels read "Local speaker 1" and "Local speaker 2". A label that stands for a channel or a group never gets a sample. Those labels are "You", "Others", "Local speaker", "Multiple speakers" and "Unknown speaker". One label holds one sample, a label that already holds a sample the user confirmed is left alone, and a vector that is empty or unusable is never written. A capture writes every sample unconfirmed and with no person. Only a sample that the user confirmed is used to recognize a voice.

### A resumed meeting

A resumed meeting stores samples only for the labels its own session shows. Each session numbers its speakers from one, so the stop step compares the new voices with the stored samples and keeps an earlier label for a new voice only when the match reaches the automatic floor. When more than one earlier label could take it, the best one must also lead the next by the margin. Every other new label takes a number past the ones the earlier transcript uses. The new samples are then written against the labels the joined transcript shows, and a label the user confirmed keeps its sample untouched. With the switch off the join still happens but no voices are compared.

### Writing and removing

The stop step writes nothing. It reads the stored samples and shows the names a save would apply in the summary. The samples and the matched names land in one transaction once the meeting row is saved, so a failure stores neither. A failed save of a new meeting leaves no speaker row at all. A failed save of a resumed meeting leaves the rows it already had. Deleting a meeting removes its samples, its name rows, its rejections and its dropped names. Clearing the meeting history takes those rows from every meeting and the merge journal that deleting one meeting leaves behind.

### Where the voices stay

The samples live in the local tables alone. They never enter the iCloud sync record of a meeting, a markdown export, the CLI output, the summary prompt or the insights payload. The stored transcript of a meeting carries speaker labels and no voice data.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/speaker-identity-capture.swift` | Shared | line 36: SpeakerIdentityCapture picks the labels of a finished meeting that get a sample and writes them with the names they match |
| `native/muesli-native/sources/muesli-native-app/speaker-print-accumulator.swift` | Shared | line 11: SpeakerPrintAccumulator folds the diarized segments of one voice into a single centroid with its longest span |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 332: insertSpeakerCapture writes the samples and the names in one transaction and skips a vector that cannot describe a voice |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10089: captureSpeakerIdentity runs the capture once the meeting row is saved |
| `native/muesli-native/sources/muesli-native-app/speaker-stop-naming.swift` | Shared | line 20: captureThenName shows the names a save would apply and writes nothing |
| `native/muesli-native/sources/muesli-native-app/speaker-resume-labels.swift` | Shared | line 23: setApart moves the labels of a resumed session past the earlier ones and keeps an earlier label only for a voice that matches |
| `native/muesli-native/sources/muesli-native-app/audio-file-import-controller.swift` | Handler | Captures the voices of an imported file on the "mixed" route after the import saves the meeting |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1154: meetingTranscriptionSettingsSection holds the "Remember voices" row and its description |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the "speaker_voice_memory" setting with its two choices and the manual-only restriction |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2511: speakerVoiceMemoryEnabled is the stored switch and starts at true |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 3871: deleteMeeting drops the speaker rows of one meeting, and clearMeetings at line 3865 drops the speaker rows of every meeting |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-identity-capture-tests.swift` | Automated test | Checks that a stored label matches the transcript, that a label the transcript does not show is dropped, that a switch set to off stores nothing and that an import stores on the "mixed" route |
| `native/muesli-native/tests/muesli-tests/speaker-print-accumulator-tests.swift` | Automated test | Checks that speech time weights the centroid, that a segment crossing the window keeps only its clipped seconds, that an invalid vector is skipped and counted, and that a long meeting still keeps one entry per voice |
| `native/muesli-native/tests/muesli-tests/speaker-identity-store-tests.swift` | Automated test | Checks that a sample reads back with its label and vector, that deleting a meeting drops its rows, that clearing the meetings drops every row and that a discarded batch removes only its own rows |
| `native/muesli-native/tests/muesli-tests/speaker-identity-privacy-tests.swift` | Automated test | Checks that the sync record, the markdown export, the CLI output, the summary prompt and the insights payload carry no vector bytes and no field name of the samples |
| `native/muesli-native/tests/muesli-tests/speaker-identity-settings-tests.swift` | Automated test | Checks that a fresh config remembers voices, that a config written without the key reads as on and that a voice request cannot flip the switch |
| `native/muesli-native/tests/muesli-tests/speaker-stop-save-failure-tests.swift` | Automated test | Checks that a failed save of a new meeting stores no speaker row and that a failed save of a resumed meeting keeps the rows it had |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/voice-memory.md`
- Origin: fork-added (speaker-identification)

Related references:
- [automatic-speaker-naming.md](automatic-speaker-naming.md) - A name follows a stored sample only when the voice matches
- [audio-file-import.md](audio-file-import.md) - The import that stores its voices on the "mixed" route
- [../meetings-library/voice-samples.md](../meetings-library/voice-samples.md) - The samples that one person holds
