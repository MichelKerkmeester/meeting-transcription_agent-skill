---
title: "Resume a finished meeting"
description: "A completed meeting can be reopened for more recording, and the new transcript is appended to the earlier one on the same meeting."
trigger_phrases:
  - "resume a finished meeting"
  - "resume recording"
  - "continue recording a meeting"
  - "append to a meeting transcript"
version: 1.0.0.0
---

# Resume a finished meeting

## 1. OVERVIEW

A completed meeting can be reopened for more recording, and the new transcript is appended to the earlier one on the same meeting.

A person uses it to add a second part to a meeting that already ended. The recording stays on the same meeting row in the list.

---

## 2. HOW IT WORKS

### Core behavior

A completed meeting lists "Resume recording" (Shift-Command-R) in its Command-K panel when no other recording or editing workflow is active. Return never resumes; it copies what the page shows. `canResumeFinishedMeeting` combines `MeetingResumePolicy` and an empty retranscription queue. The policy allows only the completed status, so a meeting that is recording, processing, note only or failed shows no resume control.

`resumeFinishedMeeting` requires a transcription model. It calls `prepareMeetingForResume`, which saves a resume snapshot, deletes the live transcript checkpoints and sets the row back to recording. muesli reuses the existing row and does not create a new meeting.

At stop, `mergedResumeResult` joins the earlier transcript and the new one with `resumeSeparator`, adds the new duration to the stored duration and merges the visual context. `SpeakerResumeLabels.setApart` renumbers the new session's labels before the join, so a new `Speaker 1` takes a number the earlier transcript does not use. A fresh label keeps an earlier label only when its voice print matches that label's stored print, and without voice memory no voices are compared. When `hasNewTranscriptContent` is true, muesli regenerates the summary from the combined transcript. When nothing new was captured, the earlier notes stay unchanged.

### Edge cases

`combinedResumeVisualContext` joins the earlier and the new context and keeps the newest `combinedVisualContextLimit` characters of the joined text. With only one of the two it returns that one uncut. Discarding a resumed recording calls `restoreResumedMeetingIfNeeded`, which returns the meeting to its completed state instead of deleting it.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-resume-policy.swift` | Shared | line 12: MeetingResumePolicy declares the resume gate and the transcript merge |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | resumeFinishedMeeting reopens the meeting and merges the result |
| `native/muesli-native/sources/muesli-native-app/speaker-resume-labels.swift` | Shared | line 23: setApart of `SpeakerResumeLabels` moves the new session's labels past the numbers the earlier transcript uses |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | The "Resume" button calls resumeFinishedMeeting |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | prepareMeetingForResume snapshots the row and reopens it for recording |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-resume-policy-tests.swift` | Automated test | Checks the completed-only gate, the separator and the visual context merge |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/resume-meeting.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [follow-up-meeting.md](follow-up-meeting.md) - Follow-up meeting
- [discard-recording.md](discard-recording.md) - Discard a recording
- [voice-memory.md](voice-memory.md) - Remember a voice across meetings
