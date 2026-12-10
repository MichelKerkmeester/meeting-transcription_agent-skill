---
title: "Re-transcribe a recording"
description: "Re-transcription runs the chosen transcription model over the saved recording again and replaces the transcript and the notes."
trigger_phrases:
  - "re-transcribe a recording"
  - "re-transcribe"
  - "run transcription again"
  - "re-transcribe saved recording"
version: 1.0.0.0
---

# Re-transcribe a recording

## 1. OVERVIEW

Re-transcription runs the chosen transcription model over the saved recording again and replaces the transcript and the notes.

A user meets it from the "Re-transcribe" menu on a finished meeting that holds a saved recording path. The run checks that the file exists when it starts. In this fork a re-transcription gives the dictionary terms to the model as hints and applies the dictionary to the new transcript.

---

## 2. HOW IT WORKS

The "Re-transcribe" menu lists the downloaded meeting transcription models. Choosing one opens the dialog "Re-transcribe saved recording?" with a "Re-transcribe" button and a "Cancel" button. The menu stays disabled while another summary or edit runs. `canRetranscribeMeeting` allows the run only for a completed or a failed meeting.

The confirmed run moves the meeting to processing and transcribes the recording in bounded windows. Speaker identification follows, then the notes are generated again and the transcript and the notes are saved together. The new labels are matched against the stored voices again before the summary runs, so the notes read the named transcript. A confirmed name follows its voice where it still leads and becomes a suggestion where it only matches loosely. A confirmed person the pass cannot place is listed under "Not matched after re-transcription". A status strip shows the phase message, a progress bar and the start of the new text. Its "Cancel" button stops the run and marks it cancelled.

A missing recording, a model that is not downloaded and a transcript without speech each end the run with their own message. A second request while a job runs reports that the app is busy. When the notes cannot be regenerated the new transcript is still saved and the strip carries a warning.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-recording-transcriber.swift` | Shared | line 244: MeetingRecordingTranscriber reads bounded windows and joins their overlapping words |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | The "Re-transcribe" menu, the confirmation dialog and the status strip |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Runs the job, gates it with `canRetranscribeMeeting` and publishes `MeetingRetranscriptionProgress` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 7233: SpeakerRetranscriptionNaming.prepare re-matches the new speaker labels by voice before the summary |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-recording-transcriber-tests.swift` | Automated test | Checks the window overlap join and the running phases of `MeetingRetranscriptionProgress` |
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks the failure status, the busy rejection and the cancellation of `retranscribe` |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/re-transcription.md`
- Origin: fork-changed (meeting-custom-words)

Related references:
- [transcript-view.md](transcript-view.md) - Shows the transcript that a re-transcription replaces
- [recording-player.md](recording-player.md) - Plays the saved audio that a re-transcription reads
- [re-transcription-speaker-names.md](re-transcription-speaker-names.md) - Keeps the speaker names across a re-transcription
