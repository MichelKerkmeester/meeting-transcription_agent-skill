---
title: "Quick note meeting"
description: "New meeting, Command-N on the Meetings list, starts a meeting recording at once, with no calendar event and no detected meeting."
trigger_phrases:
  - "quick note meeting"
  - "quick note"
  - "start a quick note"
  - "record a meeting without a calendar event"
version: 1.0.0.0
---

# Quick note meeting

## 1. OVERVIEW

New meeting, Command-N on the Meetings list, starts a meeting recording at once, with no calendar event and no detected meeting.

A person uses it when a conversation starts without a scheduled event. muesli opens the new meeting document and places the meeting in the folder selected on the Meetings screen.

---

## 2. HOW IT WORKS

The person presses Command-N on the "Meetings" list, picks "New meeting" in the action panel (Command-K), or clicks "New meeting" in the empty state of a library with no meetings. The action is disabled while a meeting is recording or starting.

`startQuickNoteMeeting` calls `startMeetingRecordingFromEntryPoint` with the title "Meeting" and the folder selected in the list. The start path checks onboarding, recording access and a downloaded transcription model. It creates the row with `createLiveMeeting` and starts the capture. muesli suppresses meeting detection while the recording runs, and the new meeting opens in the meeting document.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 8594: startQuickNoteMeeting starts a meeting titled Meeting |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | The "New meeting" action passes the selected folder to startQuickNoteMeeting |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | createLiveMeeting inserts the live meeting row |

### Validation And Tests

No test file names the symbols of this feature.

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/quick-note.md`
- Origin: upstream

Related references:
- [start-stop-meeting.md](start-stop-meeting.md) - Start and stop a meeting recording
- [follow-up-meeting.md](follow-up-meeting.md) - Follow-up meeting
