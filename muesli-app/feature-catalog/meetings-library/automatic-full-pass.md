---
title: "Automatic full pass after a meeting"
description: "After a meeting ends with a saved recording, the automatic full pass transcribes the recording again in full and replaces the live transcript, unless you edit it meanwhile."
trigger_phrases:
  - "automatic full pass"
  - "re-transcribe after each meeting"
  - "full pass after a meeting"
  - "transcript replaced after a meeting"
version: 1.0.0.0
---

# Automatic full pass after a meeting

## 1. OVERVIEW

The automatic full pass runs a whole transcription over the saved recording of a meeting that has just ended, without a click on "Re-transcribe". In this fork the pass replaces the live transcript with the full pass a moment after the meeting stops.

A user meets it after Stop, when the meeting shows "Re-transcribing" and then the transcript changes. The setting "Re-transcribe after each meeting" sits under "Recording format" in the Meetings pane of Settings and starts on.

---

## 2. HOW IT WORKS

`autoRetranscribeAfterMeeting` stores the setting in `auto_retranscribe_after_meeting` and starts as true. The setting definition `auto_full_pass` adds the toggle "Re-transcribe the recording after each meeting", and the Settings row reads "Re-transcribe after each meeting" under the recording format row. The row appears only when "Save meeting recording" is not "Never".

After a meeting stops and keeps its recording, `startAutomaticFullPassIfEnabled` asks `MeetingFullPassPolicy.shouldStart`. The policy agrees only when the setting is on, the meeting is completed, no keep-or-delete decision is pending and the saved recording path is not empty. The controller also requires `canRetranscribeMeeting`, a selected meeting model that supports meeting transcription and is downloaded. A meeting without these is skipped and one stderr line says so.

The pass calls `retranscribe(meeting:editGuard:)` with `MeetingFullPassGuard(transcript: meeting.rawTranscript, formattedNotes: meeting.formattedNotes)`. Before it saves, `allowsReplacing` compares the stored transcript and notes with the values the meeting held when the pass started. A change on either keeps the user's version and ends the pass with the message "The meeting was edited while the full pass ran, so your version was kept." The strip shows that message. The meeting editor already refuses an edit while a re-transcription runs, so the guard covers a change written another way, such as a save that was still pending when the pass began or a write from another process.

Manual notes are kept as in a manual re-transcription. A pass with a guard sends no second completion notification, because it replaces a transcript that is already visible. The pass still transcribes the recording, identifies the speakers and regenerates the notes before it saves the transcript and the notes together. A two-channel recording takes the per-channel path of `two-channel-recording`, and a one-channel recording takes the mixed path.

`automaticFullPassMeetingIDs` counts the running automatic passes. `releaseAutomaticFullPasses` cancels them, and starting a new meeting calls it before the new recording opens.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-full-pass-policy.swift` | Shared | line 10: MeetingFullPassGuard stores the transcript and notes the pass may replace |
| `native/muesli-native/sources/muesli-native-app/meeting-full-pass-policy.swift` | Shared | line 21: MeetingFullPassPolicy decides when a finished meeting gets a full pass |
| `native/muesli-native/sources/muesli-native-app/meeting-full-pass-policy.swift` | Shared | line 22: shouldStart requires the setting, a completed meeting, no pending decision and a saved recording |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 7118: startAutomaticFullPassIfEnabled starts the pass after a stop |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 7143: releaseAutomaticFullPasses cancels the running automatic passes |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 7158: retranscribe takes the edit guard and runs the full pass |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 295: editedDuringPass carries the message the strip shows |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 7401: enqueueOrShowMeetingCompletionNotification is skipped for a pass with a guard |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10087: startAutomaticFullPassIfEnabled starts the automatic pass on the stop path |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2341: autoRetranscribeAfterMeeting stores the setting and defaults to on |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | line 665: toggle exposes the auto_full_pass setting |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 3470: settingsCompactRow draws "Re-transcribe after each meeting" under the recording format |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-full-pass-policy-tests.swift` | Automated test | Checks the guard, the policy, the on default and the edit message |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/automatic-full-pass.md`
- Origin: fork-added (automatic-full-pass)

Related references:
- [re-transcription.md](re-transcription.md) - Runs the recording through transcription again
- [transcript-view.md](transcript-view.md) - Shows the transcript that a full pass replaces
- [../meeting-recording/recording-format.md](../meeting-recording/recording-format.md) - Saves the recording that a full pass reads
