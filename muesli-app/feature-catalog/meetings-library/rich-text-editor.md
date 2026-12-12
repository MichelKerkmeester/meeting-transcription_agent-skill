---
title: "Rich text notes editor"
description: "The rich text notes editor shows Markdown as styled text and applies heading, bold, bullet and checkbox commands."
trigger_phrases:
  - "rich text notes editor"
  - "markdown notes editor"
  - "bold notes"
  - "checkbox notes"
version: 1.0.0.0
---

# Rich text notes editor

## 1. OVERVIEW

The rich text notes editor shows Markdown as styled text and applies heading, bold, bullet and checkbox commands.

The user edits notes with it in the meeting detail view.

---

## 2. HOW IT WORKS

`MarkdownRichTextEditor` wraps an `NSTextView` in an `NSScrollView`. `MarkdownEditorCommand` names a `Kind` of `.heading`, `.bold`, `.bullet` or `.checkbox`. The toolbar in `meeting-detail-view.swift` sets the command, the coordinator applies it to the selection and writes the result back as Markdown.

Headings render in a larger bold font. "- [ ] " renders as "☐", "- [x] " as "☑" and "- " as "•". Completed inline markers for bold, italic and code format as the user types. Return in a nonempty bullet or checkbox line continues the list on the next line.

The editor keeps undo and automatic quote and dash substitution enabled. `isEditable` follows the meeting status and the placeholder reads "Write notes here...".

A recording meeting answers Command-Shift-M, also from inside its notes editor, and lists it as "Mark this moment" in the Command-K panel; the compact quick notes header keeps a **Mark** button with "Add a notes line with the current time (Command-Shift-M)" as its help text. Each one sends `MarkdownEditorCommand.Kind.mark` through the same coordinator as the formatting commands, and the coordinator inserts what `MeetingMark.insertion` builds, so a mark starts its own line with the clock time in square brackets and lines up with the timestamps of the transcript. The insertion goes through the text view's own insertion path, which leaves one undo step to put the notes back.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/markdown-rich-text-editor.swift` | Handler | line 51: MarkdownRichTextEditor wraps the text view and the command handling |
| `native/muesli-native/sources/muesli-native-app/markdown-rich-text-editor.swift` | Handler | line 32: MeetingMark builds the clock prefix of a mark and the insertion that starts it on its own line |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | Provides the formatting toolbar and persists edited notes |
| `native/muesli-native/sources/muesli-native-app/meeting-notes-view.swift` | Handler | Renders the same Markdown in read mode |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notes-inline-markdown-tests.swift` | Automated test | Checks inline rendering, list commands and selection reporting |
| `native/muesli-native/tests/muesli-tests/meeting-mark-moment-tests.swift` | Automated test | Checks the clock prefix of a mark, its zero padding, its time zone and the new line it starts |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/rich-text-editor.md`
- Origin: fork-changed (live-meeting-layout)

Related references:
- [meeting-notes.md](meeting-notes.md) - Edits the notes stored with a meeting
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
