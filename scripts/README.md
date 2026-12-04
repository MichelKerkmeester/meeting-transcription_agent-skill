---
title: "Muesli Meetings Scripts"
description: "The status check, the meeting digest, the guarded move, the filing hook and the vocabulary helper."
trigger_phrases:
  - "muesli meetings scripts"
  - "muesli status check script"
---

# Scripts

## 1. OVERVIEW

`scripts/` holds the five scripts a session runs on the Mac. Three never change the library. The folder move and the filing hook write to it, and each guards its write.

---

## 2. KEY FILES

| File | What it does | Writes |
| --- | --- | --- |
| [`status.sh`](./status.sh) | One `ok` or `FAIL` line per area: app, CLI, library, recordings, folders, templates, vocabulary, hook, export and privacy | No |
| [`collect_meetings.py`](./collect_meetings.py) | A digest of meetings by date, folder or person, the input for recaps, action items and filing | No |
| [`vocabulary.py`](./vocabulary.py) | Exports the custom words without any key, and counts misheard names in meetings | Only the export file you name |
| [`move_meetings.py`](./move_meetings.py) | Moves meetings into a folder with the app closed, after a backup, and reads the move back | The library |
| [`file_new_meeting.py`](./file_new_meeting.py) | The hook Muesli runs after each meeting. Files it when a rule decides and journals every decision | The library |
| [`fork.sh`](./fork.sh) | The forked app in `muesli-app/`: shows the pin, repins it to a newer upstream release, builds and installs it. See [`muesli-app/fork/README.md`](../muesli-app/fork/README.md) | `muesli-app/`, its `fork/` layer included, on a repin, the app on an install |

---

## 3. ENTRYPOINTS

```bash
bash scripts/status.sh
python3 -I scripts/collect_meetings.py --from 2026-12-01 --to 2026-12-01
python3 -I scripts/move_meetings.py --dry-run --to "<folder>" <meeting-id>
python3 -I scripts/vocabulary.py scan --from 2026-12-01
bash scripts/fork.sh status
bash scripts/fork.sh repin latest
```

Each Python script prints its options with `--help`. Muesli starts `file_new_meeting.py` itself and writes one JSON event to its stdin. Add `--dry-run` to decide and journal without writing.

| Script | Exit codes |
| --- | --- |
| `status.sh` | `0` every check is ok, `1` at least one failed |
| `collect_meetings.py` | `0` success, `1` bad input |
| `move_meetings.py` | `0` moved, `1` nothing written |
| `file_new_meeting.py` | `0` filed or left unfiled on purpose, `1` an error Muesli logs, `2` an event it does not understand |
| `vocabulary.py` | `0` success, `1` bad input, `2` no `custom_words` in `config.json` |
| `fork.sh` | `0` done or already pinned, `1` a step failed (patch conflict, test, build or check), `2` refused before any change |

---

## 4. VALIDATION

Run from the system folder:

```bash
for s in scripts/*.sh; do bash -n "$s" && shellcheck "$s" || exit 1; done && for f in scripts/*.py; do python3 -m py_compile "$f" || exit 1; done && echo ok
```

Expected output: `ok`.

---

## 5. RELATED

| Resource | What it is |
| --- | --- |
| [`../references/filing.md`](../references/filing.md) | The rules the move and the hook apply |
| [`../references/system-map.md`](../references/system-map.md) | Which changes need the app closed |
| [`../SKILL.md`](../SKILL.md) | When a session runs each script |
