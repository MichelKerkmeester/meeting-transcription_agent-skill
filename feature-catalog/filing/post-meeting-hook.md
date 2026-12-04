---
title: "Post-meeting filing hook"
description: "Muesli runs a script after each meeting that files it by the standing rules, or leaves it unfiled when the rules cannot decide."
trigger_phrases:
  - "post-meeting hook"
  - "file new meetings automatically"
  - "file_new_meeting.py"
version: 1.0.0.0
---

# Post-meeting filing hook (file_new_meeting.py)

## 1. OVERVIEW

Muesli runs a script after each meeting that files it by the standing rules, or leaves it unfiled when the rules cannot decide.

New meetings used to wait in no folder until the operator asked to file them. The hook files the clear ones as they finish and leaves the rest for a reading.

---

## 2. HOW IT WORKS

### Core Behavior

Muesli starts `scripts/file_new_meeting.py` after a recorded or imported meeting and writes `{"schemaVersion":1,"event":"meeting.completed","kind":"meeting","id":N,...}` to its stdin. The script reads the meeting's title and participants and applies the rules of `references/filing.md` §2 in order: Communities by title, the strategy person by participant list, then the title patterns of rules 3 to 10. It sets the folder only when the meeting has none. Then it starts `scripts/export_notes.py --wait-for N` in the background, which moves the meeting's notes export into its folder under `meeting-notes/` ([notes-export-tree.md](notes-export-tree.md)).

### Guards

A meeting already in a folder is left alone. A title that names the strategy person when they are not a participant stays unfiled, because that case is the operator's call. Rule 11 is never applied, so a one-off topic waits for "file my new meetings". The script finds folders by their own name, and a missing folder exits 1 with the reason, which Muesli logs to `meeting-hook.log`. An event it does not understand exits 2. Muesli writes a folder only through a one-column update, so the hook's write survives the app running.

### Rollback

Every decision is a line in `meeting-hook-filing.jsonl` beside the database. A filed meeting had no folder before, so moving it with `move_meetings.py` or in the app undoes it. `--dry-run` decides and journals without writing, and `--db PATH` points the script at a copy; the export move it starts then works in a `meeting-notes/` folder beside that copy. The export move starts only after the filing returned, so a filing that failed leaves the export folder alone.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/file_new_meeting.py` | Script | Event check, rules, guarded write and journal |
| `references/filing.md` | Shared | The rules and the hook's section 5 |
| `scripts/status.sh` | Script | Fails when the hook points at any other file |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/filing/filing-hook.md` | Manual playbook | Runs the hook on a copy: a filed meeting, a rerun and a bad event |

---

## 4. SOURCE METADATA

- Group: Filing
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `filing/post-meeting-hook.md`

Related references:
- [filing-rules.md](filing-rules.md) - the rules that decide where a meeting goes
- [guarded-folder-move.md](guarded-folder-move.md) - the move that undoes a hook decision
