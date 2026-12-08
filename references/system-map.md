---
title: "Muesli Meetings System Map"
description: "Where Muesli keeps the operator's meetings, what the bundled CLI can and cannot do, and which changes need the app closed. Loads first in every session."
trigger_phrases:
  - "muesli system map"
  - "where does muesli store meetings"
  - "muesli cli commands"
importance_tier: important
contextType: general
version: 1.0.0.0
---

# Muesli Meetings System Map

The base model of the operator's Muesli setup. Read it first, then the one routed reference.

---

## 1. OVERVIEW

### Purpose

Gives a session the setup as it is: the app, its data, the library's shape and the safe way to change each part.

### When to Use

Every session. When this file and the live library disagree, trust the library (`scripts/status.sh`, `muesli-cli`) and fix this file.

---

## 2. THE APP

| Item | Value |
|---|---|
| App | Muesli 0.8.6, `/Applications/Muesli.app`, open source at `github.com/Muesli-HQ/muesli` |
| CLI | `/Applications/Muesli.app/Contents/MacOS/muesli-cli` (not on `PATH`) |
| Data | `~/Library/Application Support/Muesli/` |
| Summaries | Backend `claude_code` (Claude Code), default template **Barter Meeting** |
| Transcription | Meetings `parakeet-v3` (since 2026-12-02), dictation `parakeet-unified`, speaker diarization of the microphone on, recordings always saved as `.m4a` |
| Recording | Auto-record and auto-stop on. Calendar meetings come from macOS Calendar through EventKit. Detected Slack calls (desktop app or browser huddle) also start recording with no click, through the fork build (`auto_record_detected_meeting_platforms = ["slack"]`, history-and-open-items.md §3) |
| Build | Fork of Muesli 0.8.6. The tree is the source: `muesli-app/` is edited directly and every change is a commit. `muesli-app/fork/UPSTREAM.json` names the upstream base, `v0.8.6`, and the upstream paths the tree does not carry. It is built and installed with `scripts/fork.sh`, signed with the Mac's own Apple Development certificate. Sparkle is off, so upstream releases do not install. `fork.sh repin` refuses, and an upstream release is taken by hand, as `muesli-app/fork/README.md` section 4 says. Only the fork is installed. The upstream app copy went to the Trash on 2026-12-04, and the signed upstream release can be downloaded again from upstream's GitHub releases |
| Code map | `muesli-app/ARCHITECTURE.md` describes the two Swift packages of the app, their targets and dependencies, the dictation and meeting flows and the build. A folder under `muesli-app/` that holds source files has a `README.md` for them. Five folders have none: the three `include/` header folders, `native/muesli-xcode` with the Xcode project spec and the sample folder of the conversion tool tests |
| Feature catalog | `muesli-app/feature-catalog/feature-catalog.md` lists what the forked app does, one entry per feature in 16 category folders. Each entry names its source files, at least one line and symbol as an anchor and whether the feature is upstream's or the fork's. `muesli-app/fork/conversion/check_catalog_anchors.py` checks the anchors, and it must run after a change to the source tree, because a changed file moves lines |
| Sync | iCloud sync **off**. Nothing leaves the Mac except Muesli's own summary call to the chosen backend, the one exception the boundary in `AGENTS.md` names |
| Time Turner | **Off**. The operator chose not to have the screen captured (history-and-open-items.md §3) |

The app was installed 2026-11-28, replacing Minutes and Biscotti, both removed.

---

## 3. DATA ON DISK

| Path under `~/Library/Application Support/Muesli/` | What it is |
|---|---|
| `muesli.db` (+ `-wal`, `-shm`) | SQLite library: meetings, folders, people, chat, search index. Schema version 1 |
| `config.json` | Settings, templates, custom words. **Also holds API keys**: read named keys only, never print the file |
| `meeting-recordings/` | One `.m4a` per meeting; the 127 imported meetings use `<local start>_<title>_<id8>.m4a` |
| `muesli-backup-*.db`, `config-backup-*.json` | Dated backups taken before each change; keep the newest few |
| `visual-memory/` | Time Turner data; empty while Time Turner is off |
| `meeting-hook-filing.jsonl`, `meeting-hook-export.log` | The filing hook's decisions, and the output of the export move it starts |
| `notes-backup-ID-YYYY-MM-DD.md`, `transcript-backup-ID-YYYY-MM-DD.txt` | A meeting's summary or transcript as it was before a change |

---

## 4. THE LIBRARY

- **Meetings**: 127 imported from Biscotti (20 Oct to 27 Nov 2026), plus every new recording. `scripts/status.sh` prints the live count and folder tree.
- **Folders**: the operator's own tree. As of 2026-12-03: `Dailies` with `D. Direction Switch`, `D. Side Quests`, `D. Product` and `D. Data & ML`; `Product Strategy`; `Design Check-in`; `Random`; `Communities`; `Barter`; `Kick-offs`. The operator renames and reshapes folders in the app, so read the tree live before filing.
- **People**: 19 people linked across meetings by email (`@getbarter.com`) or by name. The operator is one of them.
- **Imported meetings** carry `source = 'meeting'`, the Barter-style sections, a transcript in Muesli's `[HH:mm:ss] Name: text` form, the original audio and a row in `meeting_imports` (provider `granola`, workspace `Biscotti`) that stops a re-import from duplicating them.

The full data model, for writes the CLI cannot do, is [`data-model.md`](./data-model.md).

---

## 5. WHAT THE CLI DOES

`muesli-cli` in every reference of this skill stands for `/Applications/Muesli.app/Contents/MacOS/muesli-cli`, which is not on `PATH`. The commands keep the short name for reading. To run one, replace `muesli-cli` with the full path, or set `CLI="/Applications/Muesli.app/Contents/MacOS/muesli-cli"` once and replace it with `"$CLI"`. It prints JSON with `ok`, `data` and `meta`. These are the everyday commands; every other command, the 24 transcription models, the dictionary format and what this setup keeps off are in [`cli-capabilities.md`](./cli-capabilities.md). Run `muesli-cli spec` before relying on an option.

| Need | Command |
|---|---|
| Paths and schema | `muesli-cli info` |
| Find meetings | `muesli-cli meetings list --limit N [--folder-id ID]` (no date or text filter) |
| One meeting | `muesli-cli meetings get ID` |
| Replace a meeting's summary notes (`formatted_notes`) | `muesli-cli meetings update-notes ID --file notes.md` or `--stdin` |
| Transcribe a file, such as a saved recording | `muesli-cli transcribe FILE [--format json] [--model NAME] [--dictionary PATH]` (`--save-meeting` and `--summarize` ask first) |
| Search across sources | `muesli-cli history sample --from ISO --until ISO --sources meetings [--query TOPIC]` |
| Templates and chat skills | `muesli-cli skills list`, `muesli-cli skills get ID` |

It cannot change the operator's written notes (`manual_notes`), move a meeting between folders, create a folder, change a title, edit participants or change settings.

---

## 6. HOW EACH PART IS CHANGED

| Change | How | App state |
|---|---|---|
| Summary notes of one meeting | `muesli-cli meetings update-notes` | Running is fine: the CLI is Muesli's supported write path and retries a busy database. Do not edit a meeting the operator has open in the notes editor |
| Written notes (`manual_notes`) | A transaction per [`data-model.md`](./data-model.md), after a backup | **Closed** |
| Folder of a meeting | `scripts/move_meetings.py` | **Closed**; the script refuses otherwise and backs up first |
| Folder of a new, unfiled meeting | The post-meeting hook, `scripts/file_new_meeting.py` ([`filing.md`](./filing.md) §5) | Running; Muesli starts it |
| Notes export into the folder tree under `meeting-notes/` | The hook starts `scripts/export_notes.py`; after a notes edit or a move, run it with `--all` ([`filing.md`](./filing.md) §5) | Running; it only reads the database |
| Re-transcribe a meeting from its saved recording | On the operator's yes only, in the app or through Code Mode ([`improving-meetings.md`](./improving-meetings.md) §4) | Running |
| Create, rename, nest a folder | The operator, in the app | Running |
| Templates, custom words, a setting | Edit `config.json` from a backup, per [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) | **Closed** |
| Any other database field | A transaction per [`data-model.md`](./data-model.md), after a backup | **Closed** |

Quit with `osascript -e 'tell application "Muesli" to quit'`, check with `pgrep -x Muesli`, relaunch with `open -a Muesli`. After relaunching, read the change back through `muesli-cli`.
