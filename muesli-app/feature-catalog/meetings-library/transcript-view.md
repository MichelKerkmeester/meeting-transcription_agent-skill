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

`TranscriptChatMessage` splits the transcript into lines. A "[timestamp]" prefix becomes the timestamp and a known speaker label before a colon becomes the speaker. `TranscriptChatBubble` draws each line as a row with a `PeopleMonogram` beside the text, and `TranscriptChatMessage.startsSpeakerTurn` opens a turn only when the speaker changes, so the first line of a run carries the monogram and the header with the speaker and the timestamp while the lines after it keep the same text column without a second header. A numbered speaker label renders as `MeetingSpeakerLabelMenu`, a menu that shows the name applied to that speaker. It offers "Who is this…" and, while the label holds an applied name, "Not <name>" and "Clear name". Above the rows the pane lists the suggested names waiting for review and the people a re-transcription could not match. An empty transcript shows "No transcript available".

The edit action reads "Edit transcript" in transcript mode, in the Command-K panel with Option-Command-E. It opens a `TextEditor` bound to the edited transcript and saves through `updateMeetingTranscript`. When the edit changes a transcript that had structured notes, the view asks "Re-summarize Notes?" and "Not Now" keeps the existing notes.

A find bar sits above the transcript. `TranscriptFind.commandFTarget` sends Command F to it while the open meeting has a transcript to search, which `TranscriptFind.offersFind` decides. With no meeting open, with a meeting still recording or one that holds no transcript, or with Shift held, Command F opens the window-wide search instead, so the shortcut always lands in a search field. The bar holds a field with the placeholder "Find in transcript", a counter that reads "3 of 12" while there are matches and "No matches" when there are none, a previous button, a next button and a menu that stands on "All speakers" and can narrow the search to one speaker. Return steps to the next match, Shift-Return to the previous one, Escape clears the field, and a speaker filter also narrows the lines the transcript shows, because a turn is a run of adjacent lines. A meeting hit of the global search that lands in the transcript fills this bar with the matched words.

The clock time beside a line plays the saved recording. A click on the time moves the player to that moment and starts the sound when it was stopped, and a line that continues a speaker's run shows the same time link at its trailing edge on hover, so the text beside it never reflows. `TranscriptChatBubble` leaves the line the playing recording has reached tinted, which a reader follows by ear and eye at once, and once the recording has loaded, a line whose time falls past its end keeps a plain time, because a click could only jump to that end.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 10: MeetingDocumentMode declares the notes and transcript modes |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 3809: MeetingSpeakerLabelMenu names a numbered speaker label from the transcript menu |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `updateMeetingTranscript` stores transcript edits |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `updateMeetingTranscript` writes the raw transcript column |
| `native/muesli-native/sources/muesli-native-app/meeting-playback-model.swift` | Shared | `MeetingPlaybackModel` is the one player the header and the transcript lines share, so a line's time moves the header player |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/transcript-chat-message-tests.swift` | Automated test | Checks timestamp, speaker and plain line parsing |
| `native/muesli-native/tests/muesli-tests/meeting-exporter-tests.swift` | Automated test | Checks the default document mode for meetings without structured notes |
| `native/muesli-native/tests/muesli-tests/transcript-speaker-row-tests.swift` | Automated test | Checks when a line opens a speaker turn and when it continues the one before |
| `native/muesli-native/tests/muesli-tests/transcript-find-tests.swift` | Automated test | Checks the match ids, the speaker filter, the counter, the stepping, the Command F target and when an open meeting offers find |
| `native/muesli-native/tests/muesli-tests/transcript-play-from-line-tests.swift` | Automated test | Checks the offset a line gives the player and the line the clock marks as speaking |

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
