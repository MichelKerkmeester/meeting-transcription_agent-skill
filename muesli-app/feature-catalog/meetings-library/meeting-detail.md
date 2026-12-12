---
title: "Meeting detail view"
description: "The meeting detail view shows one meeting under a slim header, with the action bar on its bottom edge and every action in the Command-K panel."
trigger_phrases:
  - "meeting detail view"
  - "meeting notes and transcript"
  - "export a meeting"
  - "edit meeting notes"
version: 1.0.0.0
---

# Meeting detail view

## 1. OVERVIEW

The meeting detail view shows one meeting under a slim header, with the action bar on its bottom edge and every action in the Command-K panel.

The user reaches it by selecting a row on the "Meetings" screen.

---

## 2. HOW IT WORKS

The page keeps the document and drops the chrome above it. One 48 point header line holds a gray crumb back to where the meeting was opened, "Meetings ›" from the browser, "Timeline ›" or "Search ›" elsewhere (Escape goes back too, as its tooltip says), then the 14 point title in `MarqueeTitleTextField`, still editable in place, and a gray meta line right after it: the start time, the length for a meeting that is neither in progress nor a Granola import, and up to two people with a count for the rest. A filed meeting shows its folder as a gray tag beside the line. On the right sits the "Notes" and "Transcript" switch, each segment with its own key cap, `⌥⌘1` and `⌥⌘2`, the chosen one on a Mist plate. Command-1 and Command-2 stay with the View menu's Dictations and Meetings. A live recording shows a coral "Recording" tag with its clock, amber when paused or preparing, and a "Processing" meeting an amber tag. The notes run the full width of the page from a 28 point inset, with 14 point headings and 13 point body text in the secondary ink, so a wide window never strands them in a narrow centered column. When the meeting has a saved recording, the player sits under the header line as a raised row with a key-cap play button, the skip buttons, the waveform, the time, the speed and a `space` key cap.

`MeetingDocumentMode` and the switch pick notes or transcript. `defaultDocumentMode` returns notes for note-only, recording, processing and failed meetings. For a completed Granola import it returns notes when the manual notes or the formatted notes hold text. For any other completed meeting it returns notes when the meeting has structured notes. It returns transcript otherwise. Notes render through `MeetingNotesView` and the transcript renders as speaker bubbles. Note-only, recording, processing and failed meetings use `MarkdownRichTextEditor` for manual notes.

The 37 point action bar of the Meetings list holds the bottom edge here too. On the left it names the document, "Notes", "Transcript", "Live notes" or "Processing", or a toast for three seconds. On the right it names the Return action, then "Ask" with Command-J and "Actions" with Command-K. Return always copies what the page shows: "Copy notes" on Notes and on every page that shows the notes editor, "Copy transcript" on Transcript. Resuming a recording is never on Return, so a stray Return never starts one. Return copies only while no text field holds the keyboard. Escape goes back while no text field holds the keyboard, after it closes the composer when that is open.

Command-K opens the action panel with every action the header buttons used to hold, in sections, each with its shortcut:

- Meeting: "Copy notes" or "Copy transcript" (Shift-Command-C), "Show notes" (Option-Command-1), "Show transcript" (Option-Command-2) and "Ask about this meeting" (Command-J).
- Recording, finished meeting: "Resume recording" (Shift-Command-R), "Start a follow-up" and, with a saved recording, "Play or pause recording" (Option-Command-P).
- Recording, live meeting: "Stop recording" (Command-period, shown and left to the Meeting menu), "Pause recording" or "Resume recording", "Mark this moment" (Shift-Command-M, from the notes editor too), "Record screen…" and "Discard recording…".
- Notes: "Export…" (Command-E, a page with "Export notes" or "Export transcript" and "Export full meeting"), "Regenerate notes" (Command-R, "Apply template" after a template is chosen), "Regenerate with…" (a page of the configured providers and their models), "Change template…" (Command-T, a page of Auto, the built-in and custom templates and "Manage templates…"), "Restore previous notes" after a Regenerate, "Re-transcribe…" (a page of the downloaded meeting models) and "Edit notes" or "Edit transcript" (Option-Command-E, "Done editing" while an edit is open). A live meeting lists only "Change template…" here.
- Organize: "Rename…", "Move to folder…" (Shift-Command-M, a page of Unfiled, every folder and "New folder…"; no key on a live meeting, where Mark holds it), "Edit people…" (Shift-Command-P, a popover with the people control under the meta line) and "Show recording in Finder".
- "Delete meeting…" (Control-X), last and coral, behind the confirmation alert.

None of these keys belongs to a menu item, and each works with the panel closed. Three controls stay visible beside the header when the page needs them, one at a time: Stop on a live recording, so it never hides behind a key, "Re-transcribe" on a failed meeting with a saved recording, the only way back from that state, and the "AI notes" and "My notes" switch above the notes of a meeting that has both. While an edit is open a "Done" button sits above the editor.

The transcript pane and the exports show the speaker names applied to the meeting, and the copy does the same while no edit is in progress. `SpeakerNameLayer` writes those names over the numbered labels as the transcript is read, so the stored transcript keeps its labels. A window under 600 points wide keeps the compact quick notes header with its own buttons.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 179: MeetingDetailView builds the header, the content modes and the actions |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2416: slimHeader draws the crumb, the title, the meta line and the switch |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-chrome.swift` | Shared | line 74: MeetingDetailPrimaryAction picks what Return copies |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-chrome.swift` | Shared | line 126: MeetingDetailActionLogic lists the panel actions for each state |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-chrome.swift` | Shared | line 14: MeetingDetailShortcuts names every key of the page |
| `native/muesli-native/sources/muesli-native-app/meeting-exporter.swift` | Handler | line 115: SpeakerNameLayer.resolve writes the applied speaker names into every exported transcript |
| `native/muesli-native/sources/muesli-native-app/meeting-notes-view.swift` | Handler | Renders the notes document line by line |
| `native/muesli-native/sources/muesli-native-app/markdown-rich-text-editor.swift` | Handler | Edits manual notes in place |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-exporter-tests.swift` | Automated test | Checks the default document mode and the notes content choice |
| `native/muesli-native/tests/muesli-tests/meeting-chat-notes-action-tests.swift` | Automated test | Checks notes saving and citation handling |
| `native/muesli-native/tests/muesli-tests/meeting-detail-chrome-tests.swift` | Automated test | Checks the Return rule, the panel actions for each state, Escape and the page keys against the app menu |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-detail.md`
- Origin: fork-changed (raycast-layout-meeting-detail)

Related references:
- [meeting-notes.md](meeting-notes.md) - Edits the notes stored with a meeting
- [transcript-view.md](transcript-view.md) - Switches a meeting between notes and transcript
- [speaker-names-in-outputs.md](speaker-names-in-outputs.md) - Carries the speaker names into the transcript, the copies and the exports
