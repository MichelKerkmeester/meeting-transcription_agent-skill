---
title: "Meeting transcript view"
description: "The meeting transcript view shows a meeting's transcript as speaker bubbles and allows transcript edits."
trigger_phrases:
  - "meeting transcript view"
  - "meeting transcript"
  - "edit transcript"
  - "speaker bubbles"
version: 1.0.0.0
---

# Meeting transcript view

## 1. OVERVIEW

The meeting transcript view shows a meeting's transcript as speaker bubbles and allows transcript edits.

The user switches to it with the "Transcript" segment in the meeting detail view.

---

## 2. HOW IT WORKS

`MeetingDocumentMode` has `.notes` and `.transcript`. The segmented picker sets `documentMode`. The view starts a meeting in the mode returned by `defaultDocumentMode` unless a chat citation opens a specific mode.

`TranscriptChatMessage` splits the transcript into lines. A "[timestamp]" prefix becomes the timestamp and a known speaker label before a colon becomes the speaker. `TranscriptChatBubble` puts messages from "You" on the trailing side and shows the speaker and timestamp above the text. A numbered speaker label renders as `MeetingSpeakerLabelMenu`, a menu that shows the name applied to that speaker. It offers "Who is this…" and, while the label holds an applied name, "Not <name>" and "Clear name". Above the bubbles the pane lists the suggested names waiting for review and the people a re-transcription could not match. An empty transcript shows "No transcript available".

The edit action reads "Edit Transcript" in transcript mode. It opens a `TextEditor` bound to the edited transcript and saves through `updateMeetingTranscript`. When the edit changes a transcript that had structured notes, the view asks "Re-summarize Notes?" and "Not Now" keeps the existing notes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 10: MeetingDocumentMode declares the notes and transcript modes |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2676: MeetingSpeakerLabelMenu names a numbered speaker label from the transcript menu |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `updateMeetingTranscript` stores transcript edits |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `updateMeetingTranscript` writes the raw transcript column |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/transcript-chat-message-tests.swift` | Automated test | Checks timestamp, speaker and plain line parsing |
| `native/muesli-native/tests/muesli-tests/meeting-exporter-tests.swift` | Automated test | Checks the default document mode for meetings without structured notes |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/transcript-view.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
- [meeting-notes.md](meeting-notes.md) - Edits the notes stored with a meeting
- [name-a-speaker.md](name-a-speaker.md) - Names a numbered speaker from the transcript menu
