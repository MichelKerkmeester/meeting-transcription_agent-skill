---
title: "Guarded folder move"
description: "The one write path for moving meetings between folders, which Muesli's CLI cannot do."
trigger_phrases:
  - "guarded folder move"
  - "move meetings to a folder"
  - "move_meetings.py"
version: 1.0.0.0
---

# Guarded folder move (move_meetings.py)

## 1. OVERVIEW

The one write path for moving meetings between folders, which Muesli's CLI cannot do.

Muesli keeps meetings in memory and writes them back, so a change made under a running app can be overwritten. The script makes the move only with the app closed and leaves a backup that undoes it.

---

## 2. HOW IT WORKS

### Core Behavior

`python3 -I scripts/move_meetings.py --to "Folder" IDS` takes a folder name or a `Parent / Child` path and one or more meeting ids. It prints the old and new folder per meeting, backs up the database beside it as `muesli-backup-<stamp>-before-move.db` and moves the meetings in one transaction. It then reads every id back and prints `Updated N of N` with the backup path.

### Guards

The script refuses when Muesli is running and the target is the live library. It refuses when the schema lacks a column it writes, when the folder name is unknown or ambiguous and when an id is unknown or deleted. Each refusal exits 1 and writes nothing. `--dry-run` prints the plan and stops.

### Rollback

When the read-back finds an id outside the target folder, the script exits 1 and prints the restore step: quit Muesli, copy the backup over `muesli.db` and delete `muesli.db-wal` and `muesli.db-shm`. `--db PATH` points the script at a copy, which is how a move is rehearsed without touching the library.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/move_meetings.py` | Script | Guards, backup, transaction and per-id read-back |
| `references/filing.md` | Shared | The move procedure and the rollback |
| `references/data-model.md` | Shared | The columns a move writes |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/filing/move-while-running.md` | Manual playbook | Checks the refusal under a running app and a move on a copy |
| `manual-testing-playbook/filing/strategy-person-rule.md` | Manual playbook | Rehearses a rule-driven move with a dry run |

---

## 4. SOURCE METADATA

- Group: Filing
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `filing/guarded-folder-move.md`

Related references:
- [filing-rules.md](filing-rules.md) - the rules that decide where a meeting goes
