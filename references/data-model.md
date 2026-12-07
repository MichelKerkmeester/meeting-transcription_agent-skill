---
title: "Muesli Data Model"
description: "The tables and fields of Muesli's SQLite library that matter for writes the CLI cannot do, the triggers that keep search and chat in step, and the write procedure."
trigger_phrases:
  - "muesli database schema"
  - "muesli sqlite tables"
  - "edit muesli database"
importance_tier: normal
contextType: implementation
version: 1.0.0.0
---

# Muesli Data Model

Read this before any database write other than a folder move, which `scripts/move_meetings.py` and the post-meeting hook already handle.

---

## 1. OVERVIEW

### Purpose

Names the fields a session may need to change, how Muesli reads them, and the one safe way to write them.

### When to Use

A change to a title, participants, a recording path, a duration or anything else the CLI does not expose. Learned from Muesli's source (`native/muesli-native/sources/muesli-core/dictation-store.swift`, `storage-models.swift`) and the live database on 2026-11-28.

---

## 2. MEETINGS

| Column | Meaning |
|---|---|
| `id`, `title` | Row id used by the CLI; the title shown in the app |
| `start_time`, `end_time` | ISO-8601 UTC, `YYYY-MM-DDTHH:MM:SSZ` |
| `duration_seconds` | Shown in the app for native meetings |
| `raw_transcript` | One line per turn: `[HH:mm:ss] Speaker: text`, local clock time. Never rewrite it to change wording |
| `formatted_notes` | Markdown with `## ` sections from the applied template |
| `manual_notes` | The operator's own written notes, separate from the summary; `update-notes` never touches it |
| `source` | `meeting` (native, and the Biscotti imports), `audio_import`, `granola_import`, `ios`. `granola_import` hides the duration and labels the date "Created" |
| `folder_id` | `meeting_folders.id`, or NULL for no folder |
| `saved_recording_path` | Absolute path of the playable audio; enables Re-transcribe |
| `selected_template_id/name/kind` | The template the notes were made with; NULL means Auto |
| `deleted_at` | Set when deleted; the app's read paths and this skill's scripts filter `deleted_at IS NULL` |
| `updated_at`, `sync_dirty` | Set `updated_at = strftime('%s','now')` and `sync_dirty = 1` on every write |

---

## 3. FOLDERS, PEOPLE, IMPORTS

| Table | Shape |
|---|---|
| `meeting_folders` | `id`, `name`, `sort_order`, `parent_id` (one level of nesting is in use) |
| `meeting_participants` | Per meeting: `participant_identifier`, `display_name`, `email_address`, `insertion_order`, `source` (`manual` or `calendar`), `is_suppressed`, `person_id` |
| `meeting_people` | `id` (`person:<UUID>`), `display_name`; one row per person across meetings |
| `meeting_person_identifiers` | `identifier` to `person_id`; identifiers are `email:<address>` or `manual:<uuid>` |
| `meeting_person_emails` | `person_id`, `email`, `source_identifier` |
| `meeting_imports` | `meeting_id`, `provider` (`granola`), `document_id`, `workspace_name` (`Biscotti`), `owner_email`, `imported_at`; the importer skips a `document_id` it has seen |

---

## 4. TRIGGERS

Insert, update and delete triggers on `meetings` and `meeting_participants` rebuild the meeting's row in `global_search_documents` and mark it dirty for the meeting chat index. A plain `UPDATE` therefore keeps search and chat current; do not touch those tables by hand.

---

## 5. WRITE PROCEDURE

1. Quit Muesli and confirm `pgrep -x Muesli` prints nothing.
2. Back up: `sqlite3 "$DB" ".backup '$SUPPORT/muesli-backup-<date>-before-<reason>.db'"`.
3. Rehearse on a copy of that backup first when more than a handful of rows change.
4. Write in one transaction, setting `updated_at` and `sync_dirty`.
5. Run `PRAGMA integrity_check` and read the rows back.
6. Relaunch with `open -a Muesli`, then read the change through `muesli-cli meetings get ID`.
7. Record the change in [`history-and-open-items.md`](./history-and-open-items.md).

Rollback: quit Muesli and copy the backup over `muesli.db`, removing the `-wal` and `-shm` files beside it.
