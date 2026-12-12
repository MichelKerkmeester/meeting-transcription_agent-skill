---
title: "Meeting notes editing"
description: "Meeting notes render a meeting's Markdown as headings, lists, checkboxes and inline formatting and save edits to the meeting."
trigger_phrases:
  - "meeting notes editing"
  - "edit meeting notes"
  - "meeting notes markdown"
  - "manual notes"
version: 1.0.0.0
---

# Meeting notes editing

## 1. OVERVIEW

Meeting notes render a meeting's Markdown as headings, lists, checkboxes and inline formatting and save edits to the meeting.

The user reads and edits notes in the meeting detail view.

---

## 2. HOW IT WORKS

`MeetingNotesView` splits the `markdown` string into lines. A line that starts with "# ", "## " or "### " becomes a heading. "- [ ] " and "- [x] " become checkbox rows, "- " becomes a bullet row and a numbered line keeps its marker. Other lines render as reading text. `MarkdownInlineParser` renders bold, italic, code and links inside a line.

`notesContent` on the meeting detail view chooses the text. Note-only meetings and imported manual notes show `manualNotes`, Granola imports show `formattedNotes`, a meeting without structured notes shows its transcript under a title heading and other meetings show `formattedNotes`.

Note-only, recording, processing and failed meetings show `MarkdownRichTextEditor` bound to the manual notes. An edit calls `cacheMeetingManualNotes` and the notes toolbar shows "Saved" or "Saving..." while the store catches up. A highlighted citation range scrolls the matching line into view.

A finished meeting keeps its template, Regenerate and Copy in the action bar and the Command-K panel: Return copies the notes, "Change template…" (Command-T) picks a template and "Regenerate notes" (Command-R, "Apply template" after a choice) rewrites the notes with it through `beginSummary`; the action is disabled while a summary runs, while notes or transcript are being edited, and when the chosen summary provider cannot be used, and its help text names the provider. Before a regenerate starts, `MeetingRegenerateUndo` keeps the notes it is about to replace. Until the operator leaves the meeting, "Restore previous notes" in the panel writes them back through `updateMeetingNotes`; it hides when the notes did not change or were blank.

When a finished meeting has both typed notes and AI notes, `offersMyNotesSwitch` shows an "AI notes / My notes" switch on the toolbar. **My notes** shows `manualNotes`, and Copy, **Edit notes** and **Export notes** follow whichever notes are showing, because `showsMyNotes` threads through `notesContent`, `notesSource`, `notesCopyContent` and `notesExportOverride`. The automatic export after a meeting does not read this view state and keeps writing the AI notes.

A click on a checkbox square in a finished meeting's notes ticks or unticks that line and saves it. `onToggleCheckbox` hands the clicked line to `MeetingNotesCheckbox.toggled`, which flips that one marker of the stored text and leaves every other line as it was, and the view saves the result through the notes source it is showing. Only the square takes the click, so a drag across the words still selects text. The squares answer clicks while no citation narrows the view, the notes are not being edited and the meeting is no longer being captured, and the saved line reads as a ticked box in the notes and in the PDF and HTML export.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-notes-view.swift` | Handler | line 7: MeetingNotesView renders lines and inline Markdown |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | `notesContent` chooses the notes source and hosts the editor |
| `native/muesli-native/sources/muesli-native-app/markdown-inline-parser.swift` | Shared | Parses inline bold, italic, code and links |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `updateMeetingNotes` and `updateMeetingManualNotes` persist edits |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notes-inline-markdown-tests.swift` | Automated test | Checks inline Markdown, block markers and whitespace |
| `native/muesli-native/tests/muesli-tests/meeting-notes-switch-tests.swift` | Automated test | Checks when the My notes switch is offered and that content, copy, export and save follow it |
| `native/muesli-native/tests/muesli-tests/meeting-regenerate-undo-tests.swift` | Automated test | Checks which meeting and which notes Restore previous notes puts back |
| `native/muesli-native/tests/muesli-tests/meeting-notes-checkbox-tests.swift` | Automated test | Checks the tick and the untick of a notes line, the indentation and line ending it keeps and the lines it leaves alone |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-notes.md`
- Origin: fork-changed (meeting-notes-toolbar)

Related references:
- [rich-text-editor.md](rich-text-editor.md) - Formats notes with Markdown commands
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
