---
title: "Meeting detail view"
description: "The meeting detail view shows one meeting with its title, metadata, folder, notes, transcript and media."
trigger_phrases:
  - "meeting detail view"
  - "meeting notes and transcript"
  - "export a meeting"
  - "edit meeting notes"
version: 1.0.0.0
---

# Meeting detail view

## 1. OVERVIEW

The meeting detail view shows one meeting with its title, metadata, folder, notes, transcript and media.

The user reaches it by selecting a row on the "Meetings" screen.

---

## 2. HOW IT WORKS

The header shows the title in `MarqueeTitleTextField` and a metadata line with the start time. Outside the compact quick notes header the line also shows the word count unless the meeting is recording or processing. It shows the duration for a meeting that is neither in progress nor a Granola import. A folder pill opens the folder menu and the people control summarizes the attached people. When the meeting has a screen recording, the media area shows it in a player with transport controls. The back button reads "Back to Meetings" when the meeting was opened from the browser.

A segmented picker switches between "Notes" and "Transcript" through `MeetingDocumentMode`. `defaultDocumentMode` returns notes for note-only, recording, processing and failed meetings. For a completed Granola import it returns notes when the manual notes or the formatted notes hold text. For any other completed meeting it returns notes when the meeting has structured notes. It returns transcript otherwise. Notes render through `MeetingNotesView` and the transcript renders as speaker bubbles.

For a completed meeting, the read-only content has a "Copy" button. The header offers "Export" with "Export Full Meeting" and one more item, "Export Notes" or "Export Transcript" by the document mode, an edit action labelled "Edit Notes" or "Edit Transcript" and a "Delete Meeting" action behind a confirmation alert. Note-only, recording, processing and failed meetings use `MarkdownRichTextEditor` for manual notes.

The transcript pane and the "Export" menu show the speaker names applied to the meeting, and "Copy" does the same while no edit is in progress. `SpeakerNameLayer` writes those names over the numbered labels as the transcript is read, so the stored transcript keeps its labels.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 101: MeetingDetailView builds the header, the content modes and the actions |
| `native/muesli-native/sources/muesli-native-app/meeting-exporter.swift` | Handler | line 115: SpeakerNameLayer.resolve writes the applied speaker names into every exported transcript |
| `native/muesli-native/sources/muesli-native-app/meeting-notes-view.swift` | Handler | Renders the notes document line by line |
| `native/muesli-native/sources/muesli-native-app/markdown-rich-text-editor.swift` | Handler | Edits manual notes in place |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-exporter-tests.swift` | Automated test | Checks the default document mode and the notes content choice |
| `native/muesli-native/tests/muesli-tests/meeting-chat-notes-action-tests.swift` | Automated test | Checks notes saving and citation handling |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-detail.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [meeting-notes.md](meeting-notes.md) - Edits the notes stored with a meeting
- [transcript-view.md](transcript-view.md) - Switches a meeting between notes and transcript
- [speaker-names-in-outputs.md](speaker-names-in-outputs.md) - Carries the speaker names into the transcript, the copies and the exports
