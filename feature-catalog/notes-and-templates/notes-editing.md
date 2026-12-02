---
title: "Notes editing"
description: "Changes to a meeting's notes that keep the rest of the document intact, with the summary and the operator's written notes handled by different paths."
trigger_phrases:
  - "notes editing"
  - "edit meeting notes"
  - "tick off an action item"
  - "muesli-cli meetings update-notes"
version: 1.0.0.0
---

# Notes editing (muesli-cli meetings update-notes)

## 1. OVERVIEW

Changes to a meeting's notes that keep the rest of the document intact, with the summary and the operator's written notes handled by different paths.

Each meeting holds two notes documents: the summary Muesli generates from a template and the notes the operator types. Muesli's CLI reaches only the summary, so the path depends on where the line sits.

---

## 2. HOW IT WORKS

### The Summary

`muesli-cli meetings update-notes ID --file notes.md` replaces the whole summary (`formatted_notes`). The session reads `formattedNotes` from `muesli-cli meetings get ID`, saves that copy as the rollback, changes only the asked line and writes the full document back. The CLI is Muesli's supported write path, so this works while the app runs, as long as the meeting is not open in the notes editor. The `## ` sections of the template stay as they were.

### The Written Notes

The operator's written notes (`manual_notes`) have no CLI path. `update-notes` never touches them. The session asks the operator to change them in the app. When the operator wants it done for them, the session writes them with Muesli closed, after a backup, per `references/data-model.md`.

### Edge Cases

Regenerating a summary in the app replaces the whole summary and keeps the written notes. Re-transcribing replaces the transcript and regenerates the summary. The session does neither unasked. It never edits the transcript.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/templates-and-vocabulary.md` | Shared | The notes rules |
| `references/recaps-and-actions.md` | Shared | How an action item is ticked |
| `references/data-model.md` | Shared | The written-notes column and the write procedure |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/notes-and-templates/tick-action-item.md` | Manual playbook | Ticks one summary item and checks the rest of the notes |

---

## 4. SOURCE METADATA

- Group: Notes and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `notes-and-templates/notes-editing.md`

Related references:
- [templates-and-vocabulary.md](templates-and-vocabulary.md) - the templates that shape the summary
