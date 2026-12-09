---
title: "Rename a meeting"
description: "The title of a meeting is an editable field in the meeting header that writes each new name to the meeting."
trigger_phrases:
  - "rename a meeting"
  - "edit the meeting title"
  - "meeting title"
  - "change a meeting name"
version: 1.0.0.0
---

# Rename a meeting

## 1. OVERVIEW

The title of a meeting is an editable field in the meeting header that writes each new name to the meeting.

A user meets it at the top of the meeting detail, above the start time and the duration.

---

## 2. HOW IT WORKS

The header holds `MarqueeTitleTextField` in both the wide and the compact layout. The field shows the text "Meeting Title" while the title is empty. A click on the text starts editing.

Each change caches the text and schedules the save, so typing does not write on every key. Pressing Return saves at once. The "Stop" recording button saves a pending title before it stops the recording.

A title wider than its column scrolls while the pointer rests on it. Reduce Motion keeps the title still. `updateMeetingTitle` writes the new name to the meeting and schedules a sync after the local change.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2311: MarqueeTitleTextField shows and edits the title, in the header and in the compact header |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `updateMeetingTitle` writes the new name while `cacheMeetingTitle` holds the pending text |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-title-layout-tests.swift` | Automated test | Checks that `MarqueeTitleTextField` fills its pane width and keeps one line |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-title-edit.md`
- Origin: upstream

Related references:
- [meeting-detail.md](meeting-detail.md) - The meeting detail view that holds the title field
- [meeting-notes.md](meeting-notes.md) - Edits the notes of the same meeting
