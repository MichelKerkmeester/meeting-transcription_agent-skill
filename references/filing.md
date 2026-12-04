---
title: "Muesli Filing Rules"
description: "Which folder each kind of meeting belongs in, the operator's standing rules, and the procedure for moving meetings safely."
trigger_phrases:
  - "file my meetings"
  - "move meetings to folder"
  - "muesli folder rules"
importance_tier: important
contextType: implementation
version: 1.0.0.0
---

# Muesli Filing Rules

The operator's folder tree and the rules that decide where a meeting goes.

---

## 1. OVERVIEW

### Purpose

Keeps filing consistent with what the operator already decided, and moves meetings without losing a change.

### When to Use

"File my new meetings", "move all meetings with X to Y", or any request about folders. Read the live tree first with `bash scripts/status.sh`: the operator renames folders in the app.

---

## 2. STANDING RULES

Apply them in this order; the first that matches wins. The four daily subfolders sit under `Dailies` (operator, 2026-11-30; the parent was renamed from `Daily - Direction Switch` and the empty old daily folders were deleted by 2026-12-02).

| # | Rule | Folder |
|---|---|---|
| 1 | Anything about Communities (title or topic) | `Communities` |
| 2 | **The strategy person took part**, unless rule 1 matched (operator, 2026-11-28) | `Product Strategy` |
| 3 | Title starts `Daily - Direction switch`, or `Retro - Direction switch team` | `Dailies / D. Direction Switch` |
| 4 | Title starts `Daily - Side quest team`, or `Retro - Side quest team` | `Dailies / D. Side Quests` |
| 5 | Title starts `Daily - Product` | `Dailies / D. Product` |
| 6 | Any other daily stand-up, such as `Data & ML daily` | `Dailies / D. Data & ML` |
| 7 | `Product+Tech Strategy Sync`, `Product prios weekly`, `WBR - Engineering`, product data and metrics sessions | `Product Strategy` |
| 8 | `Branding + Design — Check-in`, design system, UI QC and brand work | `Design Check-in` |
| 9 | Company-wide sessions: `[Mandatory]`, monthly wrap-ups and snapshots | `Barter` |
| 10 | A project `Kick off` | `Kick-offs` |
| 11 | Everything else: 1:1s, ad-hoc syncs, one-off topics | `Random` |

The strategy person is the colleague this rule names. The name is set on your machine, never in the repository: `strategy_person` in the git-ignored `local-settings.json` at the system root, or the `MUESLI_STRATEGY_PERSON` environment variable. With neither set, rule 2 is off.

"Took part" means the person is a participant (`collect_meetings.py --person NAME`), not only named in the title. A title that names someone who is not in the transcript is the operator's call: ask. The operator filed the one such meeting so far (id 87) in `Product Strategy` on 2026-12-01.

When a folder in this table no longer exists, stop and ask; never create or rename folders yourself.

---

## 3. PROCEDURE

1. `bash scripts/status.sh` for the live tree and the unfiled count.
2. Pick the meetings: `python3 -I scripts/collect_meetings.py --unfiled --format json`, or `--person`, `--folder`, `--from/--to`.
3. Decide each meeting's folder from §2 and show the operator the plan when it moves more than a few meetings or touches a rule-1 or rule-2 edge case.
4. Rehearse: `python3 -I scripts/move_meetings.py --dry-run --to "Product Strategy" 75 9`.
5. Quit Muesli, then run the same command without `--dry-run`. It refuses while Muesli runs, backs up the database and prints old and new folder per meeting.
6. `open -a Muesli`, then `muesli-cli meetings list --folder-id ID` to read the result back.
7. Add a dated line to [`history-and-open-items.md`](./history-and-open-items.md); record a new standing rule in §2 when the operator states one, and add it to `scripts/file_new_meeting.py` when a title or participant decides it (§5).

Rollback: the script prints its backup path; quit Muesli, copy it over `muesli.db`, and delete `muesli.db-wal` and `muesli.db-shm` beside it.

---

## 4. STRUCTURE REVIEW

Checks whether the tree itself still fits the library. It proposes; the operator creates, renames and deletes folders in the app, and states any new rule.

1. Read the tree and counts: `bash scripts/status.sh`.
2. Find recurring series and where they sit:
   ```bash
   sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" "select m.title, count(*) n, min(date(m.start_time)), max(date(m.start_time)), group_concat(distinct coalesce(f.name,'(none)')) from meetings m left join meeting_folders f on f.id=m.folder_id where m.deleted_at is null group by lower(m.title) having n>=3 order by n desc"
   ```
3. Look for these signals:

| Signal | Proposal |
|---|---|
| A series of three or more with no rule in §2 | A rule naming its folder, for the operator to state |
| A series split across folders, or partly `(none)` | Move the strays by §3 |
| An empty folder, or a parent that only holds subfolders | Delete or rename it in the app, the operator's call |
| `Random` holding a recurring title or a clear topic | A new rule or folder |
| A folder far larger than the rest | Subfolders, as the operator did for the dailies |
| A rule naming a folder that no longer exists | Stop and ask, per §2 |

4. Write the proposal as three short lists: folder changes for the operator in the app, rule changes for §2, and moves to run by §3 after the folders exist. Change nothing before the operator answers.

On 2026-12-01 the review found the newest dailies still unfiled, which §3 files, `Daily - Data & ML` empty, and the parent `Daily - Direction Switch` holding only subfolders.

---

## 5. POST-MEETING HOOK

Muesli runs `scripts/file_new_meeting.py` after each recorded or imported meeting (operator, 2026-12-01). It sends the meeting id as JSON on stdin and logs a failure with its stderr to `meeting-hook.log` in its support folder.

The hook files a meeting only when it sits in no folder, using the rules in §2 in their order:

- Rule 1 by a title holding "communit", rule 2 by the strategy person in the participant list, rules 3 to 10 by the title patterns in the table.
- A title that names the strategy person when they are not a participant stays unfiled: the ask case above.
- Rule 11 is not applied. A one-off topic often belongs in `Product Strategy` or `Design Check-in`, which only reading the meeting decides, so it stays unfiled for "file my new meetings".
- It finds a folder by its own name, such as `D. Product`, so renaming a parent folder changes nothing. A missing folder stops it with a logged error and leaves the meeting unfiled.

Every decision is a line in `meeting-hook-filing.jsonl` beside the database: the id, title, rule, folder and outcome (`filed`, `already-filed`, `ask-operator`, `unmatched`). Muesli writes a folder only through a one-column update, so the hook can write while the app runs. Replayed over the library on 2026-12-01, it agreed with all 101 meetings it would file and left 32 for a reading.

To check it, read the last lines of both logs. To roll a meeting back, move it with `move_meetings.py` or in the app: before the hook it had no folder. To turn it off, untick the post-meeting hook in Muesli's settings and record the change.

### Notes Export Tree

Muesli writes each new meeting's notes flat into `meeting-notes/`. The tree under it mirrors the folders in Muesli: `meeting-notes/Dailies/D. Product/2026-12-02-daily-product-notes.md`, with unfiled meetings at the top level (operator, 2026-12-02).

- After filing, the hook starts `scripts/export_notes.py --wait-for ID` in the background, so Muesli is never held. It waits up to five minutes for the meeting's export, then moves every export whose header names one meeting into that meeting's folder. Its output goes to `meeting-hook-export.log` beside the database.
- An export is matched to its meeting by the title and the date line of its header. A file no meeting matches, or several do, stays where it is and is reported.
- Re-transcribing or editing notes does not re-export. After a notes edit, or when you move meetings between folders, run `python3 -I scripts/export_notes.py --all`: it rewrites every export in Muesli's format and moves or removes older copies. `--sweep` only moves files, and `--dry-run` reports without writing.
- A second meeting with the same file name on the same day gets `-2` before `-notes`.

The format matches Muesli's own export byte for byte: the title, date, duration, word count and template, the notes, and Muesli's footer kept in `assets/export-footer.txt`.
