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

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-notes.md`
- Origin: upstream

Related references:
- [rich-text-editor.md](rich-text-editor.md) - Formats notes with Markdown commands
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
