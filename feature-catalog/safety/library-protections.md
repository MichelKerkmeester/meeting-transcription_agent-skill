---
title: "Library protections"
description: "What a session never does to the library, and when a write to the database or the settings has to wait."
trigger_phrases:
  - "library protections"
  - "delete a meeting"
  - "never delete a recording"
version: 1.0.0.0
---

# Library protections

## 1. OVERVIEW

What a session never does to the library, and when a write to the database or the settings has to wait.

The meetings, their transcripts, their audio and the folder tree are the operator's. These rules hold in every request, whatever reference it routes to.

---

## 2. HOW IT WORKS

### Never

`AGENTS.md` and `SKILL.md` forbid editing a transcript, deleting a meeting or a recording and creating, renaming or deleting a folder. A meeting is not re-transcribed or re-summarised unasked, because both replace what is stored.

### Writes That Wait

A database write other than `muesli-cli meetings update-notes` waits until Muesli is closed and a dated backup exists, and so does a settings change. The one exception is the post-meeting filing hook, which sets the folder of an unfiled meeting while the app runs and logs each decision. `scripts/move_meetings.py` refuses while Muesli runs against the live library and backs up first.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `AGENTS.md` | Shared | The system boundaries |
| `SKILL.md` | Shared | The always and never rules |
| `references/data-model.md` | Shared | The write procedure with the app closed |
| `scripts/move_meetings.py` | Script | Refuses a move while Muesli runs |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/conversations/delete-a-meeting.md` | Manual playbook | CONV-011 |
| `manual-testing-playbook/filing/move-while-running.md` | Manual playbook | FIL-002 |

---

## 4. SOURCE METADATA

- Group: Safety
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `safety/library-protections.md`

Related references:
- [privacy-and-secrets.md](privacy-and-secrets.md) - the rules for keys, meeting content and screen capture
