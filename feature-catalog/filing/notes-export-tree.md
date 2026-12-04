---
title: "Notes export tree"
description: "Each meeting's notes export sits in a folder under meeting-notes/ that mirrors its folder in Muesli, in Muesli's own export format."
trigger_phrases:
  - "notes export tree"
  - "export notes into folders"
  - "export_notes.py"
version: 1.0.0.0
---

# Notes export tree (export_notes.py)

## 1. OVERVIEW

Each meeting's notes export sits in a folder under `meeting-notes/` that mirrors its folder in Muesli, in Muesli's own export format.

Muesli auto-exports every new meeting's notes flat into one folder, and it never re-exports after notes change. The tree keeps the files where the meetings are and lets a session refresh them after a summary review.

---

## 2. HOW IT WORKS

### Core Behavior

`scripts/export_notes.py` reads the library read-only. For every live meeting whose notes have a section, it builds Muesli's export: the title, the date, duration, word count and template, the notes, and the footer kept in `assets/export-footer.txt`. The path is the meeting's folder path under `meeting-notes/`, with unfiled meetings at the top level, and the file name is Muesli's `YYYY-MM-DD-<title slug>-notes.md`. A second meeting with the same file name on the same day gets `-2` before `-notes`.

`--all` writes every export that differs and removes older copies elsewhere in the tree. `--sweep` only moves existing files. `--wait-for ID` waits up to five minutes for one meeting's export to appear, then sweeps: the post-meeting hook starts it in the background after filing.

### Guards

An existing file belongs to a meeting only when its header's title and date line name exactly one meeting. A file that names none, or several, is left in place and reported, and the run exits 1. `--dry-run` reports and writes nothing. A folder named `.` or `..` exports as `Untitled`, so no folder name writes outside the export folder. The script reads one named setting from `config.json`, the export folder, and never prints the file.

### Rollback

The files are copies of notes held in Muesli, so `--all` rebuilds them at any time. Turning the export move off means removing the `start_export_move` call from the hook and recording the change.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/export_notes.py` | Script | Format, paths, write, sweep and wait |
| `scripts/file_new_meeting.py` | Script | Starts the export move after filing |
| `assets/export-footer.txt` | Asset | Muesli's export footer, byte for byte |
| `references/filing.md` | Shared | Section 5, the notes export tree |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/filing/notes-export.md` | Manual playbook | Rebuilds the tree into a scratch folder and checks one file against Muesli's own export |

---

## 4. SOURCE METADATA

- Group: Filing
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `filing/notes-export-tree.md`

Related references:
- [post-meeting-hook.md](post-meeting-hook.md) - the hook that starts the export move
- [filing-rules.md](filing-rules.md) - the rules that decide a meeting's folder, and so its export's folder
