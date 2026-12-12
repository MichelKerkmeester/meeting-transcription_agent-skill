---
title: "Discard a recording"
description: "Discard stops a running meeting recording and removes the captured audio, with a choice about the written notes."
trigger_phrases:
  - "discard a recording"
  - "discard meeting recording"
  - "throw away meeting audio"
  - "delete a meeting draft"
version: 1.0.0.0
---

# Discard a recording

## 1. OVERVIEW

Discard stops a running meeting recording and removes the captured audio, with a choice about the written notes.

A person reaches it from "Discard recording…" in the Command-K panel of a live meeting, the "Discard recording" button of the compact quick notes header, the "Meeting" menu or the status bar menu.

---

## 2. HOW IT WORKS

`discardMeetingWithConfirmation` opens the alert "Discard recording?" with the buttons "Discard" and "Cancel". The informative text reads "This will stop the meeting recording and delete all captured audio. This cannot be undone."

When the meeting holds manual notes, the alert adds "Will delete:" with "Recording audio" checked and a "Manual notes" checkbox. The discard button reads "Discard Recording" and changes to "Discard" when the checkbox is on. `discardResolution` maps the answer to a `MeetingDiscardResolution`: discard the recording, keep the notes or delete the draft.

`discardMeetingRecording` cancels a pending start, stops the capture and calls `discard` on the session, which removes the temporary microphone and system audio files. It clears the live transcript and the audio warning, then resolves the row. `keepManualNotesAfterDiscard` saves the notes and marks the meeting "Note only". `deleteManualNotesDraftAfterDiscard` removes the row. A resumed meeting returns to its completed state through `restoreResumedMeetingIfNeeded`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 9625: discardMeetingRecording stops the capture and resolves the row |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | The "Discard recording" button opens the confirmation |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | The status bar menu offers "Discard Meeting Recording..." |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | discard removes the temporary microphone and system audio files |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | restoreResumedMeetingIfNeeded restores a resumed meeting from its snapshot |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks how alert responses map to discard resolutions |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/discard-recording.md`
- Origin: upstream

Related references:
- [recording-save-policy.md](recording-save-policy.md) - Save the meeting recording
- [resume-meeting.md](resume-meeting.md) - Resume a finished meeting
