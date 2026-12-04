---
name: sk-muesli-meetings
description: "Run the operator's Muesli meeting library: file meetings, write daily and weekly recaps, roll up action items, edit notes safely."
allowed-tools: [Read, Write, Edit, Bash, Glob, Grep]
version: 1.1.3.0
---

<!-- Keywords: muesli, meetings, meeting notes, transcript, recap, daily recap, weekly recap, action items, to-dos, decisions, file meetings, move meetings, folders, product strategy, daily, sam, barter meeting template, barter daily, custom words, vocabulary, dictionary, muesli-cli, re-transcribe, recordings, biscotti import, transcription model, speaker names, improve transcript, reading copy, folder structure, export notes, meeting-notes, export tree -->

# Muesli Meetings Operator

Runs the operator's Muesli meeting library on this Mac: about 130 Barter meetings with notes, transcripts and audio, filed in the operator's folders. A session reads the library through Muesli's bundled CLI, writes recaps from it, files meetings by the operator's rules, and changes the database or settings only with the app closed and a backup taken.

Muesli's own `muesli-agent` skill covers reading meetings and replacing notes. This skill adds what it lacks: the operator's folders and filing rules, recaps without screen capture, action-item roll-ups, the Barter templates and vocabulary, workflows for improving a meeting after it is recorded, and the history of the setup.

---

## 1. WHEN TO USE

### Activation Triggers

Use this skill when the request:
- asks for a daily or weekly recap, open action items, or what was decided in or across meetings,
- asks to file, move or regroup meetings, or states a filing rule ("put all X meetings in Y"),
- asks to rewrite or tick off something in a meeting's notes,
- asks about the Barter templates, the custom vocabulary or a word Muesli keeps getting wrong,
- asks to improve a meeting's transcript reading, speaker names or summary, or which transcription model works best,
- asks what `muesli-cli` can do, or to review the vocabulary or the folder structure as a whole,
- asks for the status of Muesli, its recordings, or the to-do list of the setup.

Representative phrases: "daily recap", "weekly recap", "what's open for me", "file my new meetings", "move all meetings with the strategy person to Product Strategy", "Muesli keeps writing Michelle", "label the speakers in today's meeting", "which transcription model is best", "review my folder structure".

### When NOT to Use

- Recording, joining or stopping a meeting live: the operator does that in the app.
- Creating, renaming or nesting folders: the operator does that in the app; this skill files into the folders that exist.
- Time Turner, screen history or Vidshot captures: off by the operator's decision.

---

## 2. SMART ROUTING

[`references/system-map.md`](./references/system-map.md) loads first in every session as the base model. The request's topic then adds one or two references: filing with the structure review, recaps and action items, notes with templates and the vocabulary review, improving one meeting, the CLI capabilities, the data model for other database writes, or the history and open items.

A request that is not about the Muesli library matches nothing here. Say so instead of loading a near-miss reference.

The machine router, its intent signals and resource map live in [`ROUTER.md`](./ROUTER.md), which calls `discover_markdown_resources()` and `_guard_in_skill()` and returns `UNKNOWN_FALLBACK` on no match. Read it before loading a skill-local resource.

---

## 3. HOW IT WORKS

### Workflow

1. **Orient.** Read `references/system-map.md`, then the routed reference. Before a change, read `references/history-and-open-items.md`.
2. **Check.** Run `bash scripts/status.sh` (read-only, under a second). It prints the live folder tree, the counts and whether the templates and privacy settings are as expected.
3. **Read.** Use `scripts/collect_meetings.py` for ranges, people, folders and open action items, and `muesli-cli meetings get ID` for one full meeting. Any other CLI command or option comes from `references/cli-capabilities.md`, checked against `muesli-cli spec`.
4. **Act with a rollback.** The summary notes (`formatted_notes`) change through `muesli-cli meetings update-notes`; the operator's written notes (`manual_notes`) have no CLI path and change per `references/data-model.md`. Folder moves go through `scripts/move_meetings.py`, which refuses while Muesli runs against the live library and backs up first. Settings and other database fields change with Muesli closed, after a backup, per the routed reference. To restore, quit Muesli, copy the dated backup (`muesli-backup-<date>-before-<reason>.db`, or the path `move_meetings.py` prints) over `muesli.db` and delete `muesli.db-wal` and `muesli.db-shm` beside it.
5. **Verify.** Relaunch Muesli when it was closed, read the change back through `muesli-cli`, and rerun `scripts/status.sh`.
6. **Record.** Append a dated line to `references/history-and-open-items.md`, and record any new standing rule in the routed reference.
7. **Report** in plain words: the outcome, what changed and how it was checked, and the one thing that is the operator's to do.

### Output Contract

A recap is decision-first and short, with owners and the meeting each point came from. A change report starts with the outcome, then what changed and how it was proven. Every command the operator must type is one line.

### Verification

`bash scripts/status.sh` exits 0 and prints no `FAIL` line. After a change to the skill itself, run the scenarios in [`manual-testing-playbook/manual-testing-playbook.md`](./manual-testing-playbook/manual-testing-playbook.md). Each feature they check is described in [`feature-catalog/feature-catalog.md`](./feature-catalog/feature-catalog.md).

---

## 4. RULES

### ✅ ALWAYS

- Treat the live library as the source of truth. Read the folder tree before filing; the operator renames folders.
- Apply the standing rules in `references/filing.md` in their order. Ask when a meeting sits on a rule's edge.
- Quit Muesli and take a dated backup before any write outside `update-notes`, then relaunch and read the result back.
- Build recaps only from notes and transcripts. Say when a meeting has no notes.
- Name a speaker only where the transcript ties the line to that person (`references/improving-meetings.md` §5), and save the summary before every `update-notes`.
- Pass the exported dictionary from `scripts/vocabulary.py export` to `transcribe --dictionary`, never `config.json`.
- Keep meeting content, names and email addresses in the chat, Muesli and this private folder. The one exception is Muesli's own summary call to the backend the operator set, and `transcribe --summarize` waits for the operator's yes.

### ❌ NEVER

- Never print `config.json` or any API key in it. Read named keys only.
- Never edit `raw_transcript`, delete a meeting or delete a recording.
- Never create, rename or delete a folder.
- Never turn on Time Turner or iCloud sync without the operator's yes, and never point the post-meeting hook at anything but `scripts/file_new_meeting.py`.
- Never re-transcribe or re-summarize a meeting unasked: re-transcribing replaces the transcript and regenerates the summary (written notes are kept), and re-summarizing replaces the summary.
- Never run `transcribe --save-meeting` or `--summarize`, or `model-terms --accept`, without the operator's yes, and never run a `time-turner` or `captures` command.

### ⚠️ ESCALATE IF

- A folder a rule names no longer exists, or a meeting matches two rules.
- `move_meetings.py` reports a schema change, or a read-back does not match.
- `status.sh` shows missing recordings, a failed `quick_check` or Time Turner on.
- The same symptom survives three fixes.

---

## 5. SUCCESS CRITERIA

The task is complete when:
- the requested outcome is visible through `muesli-cli` or the app,
- `scripts/status.sh` passes after any change,
- the history file and any changed rule match the new state,
- the reply names any open item that is the operator's.

---

## 6. INTEGRATION POINTS

### Inputs

- Muesli 0.8.6 and its bundled `muesli-cli`, the library under `~/Library/Application Support/Muesli/`, and `python3` and `sqlite3` from macOS.

### Outputs

- Recaps in the chat, notes written back to Muesli, folder moves with backups, notes exports under `meeting-notes/` in Muesli's folder tree, and dated lines in `references/history-and-open-items.md`.

### Related Workflows

- Muesli's `muesli-agent` skill (in the Muesli repository) defines the CLI contract this skill builds on.
- `system-spec-kit` (in the Skilled repository) owns the spec packets under `specs/personal/muesli/`.
- The operator's guide is [`USER-GUIDE.md`](./USER-GUIDE.md). Keep it in step when a procedure the operator follows changes.

---

## 7. REFERENCES AND RELATED RESOURCES

### Core References

- [`references/system-map.md`](./references/system-map.md): the app, its data, the CLI and how each part is changed.
- [`references/filing.md`](./references/filing.md): folder rules, the move procedure and the structure review.
- [`references/recaps-and-actions.md`](./references/recaps-and-actions.md): daily and weekly recaps, action items, questions across meetings.
- [`references/templates-and-vocabulary.md`](./references/templates-and-vocabulary.md): notes, the Barter templates, custom words and the vocabulary review.
- [`references/data-model.md`](./references/data-model.md): tables, triggers and the write procedure.
- [`references/history-and-open-items.md`](./references/history-and-open-items.md): timeline, open items, settled decisions.
- [`references/cli-capabilities.md`](./references/cli-capabilities.md): every `muesli-cli` command, model and dictionary format, with this setup's verdict for each.
- [`references/improving-meetings.md`](./references/improving-meetings.md): checking a meeting, reading copies, model comparison, speaker names and summary review.

### Templates and Assets

- `assets/config-snapshot/`: the Barter templates as of 2026-11-28 and the custom vocabulary as of 2026-12-01, for restoring after a reset.
- `scripts/status.sh`: the read-only status check.
- `scripts/collect_meetings.py`: the read-only meeting digest for recaps and filing.
- `scripts/move_meetings.py`: the guarded folder move.
- `scripts/file_new_meeting.py`: the post-meeting hook that files a new meeting by the standing rules, then starts the export move.
- `scripts/export_notes.py`: the notes export into a `meeting-notes/` tree that mirrors Muesli's folders; `--all` rewrites every export after notes edits or moves.
- `assets/export-footer.txt`: Muesli's export footer, kept so a rewritten export matches Muesli's own byte for byte.
- `scripts/vocabulary.py`: the key-free dictionary export and the read-only mishearing scan.

### Catalog and Playbook

- [`feature-catalog/feature-catalog.md`](./feature-catalog/feature-catalog.md): what the skill does today, one entry per feature with its source anchors.
- [`manual-testing-playbook/manual-testing-playbook.md`](./manual-testing-playbook/manual-testing-playbook.md): one or more scenarios per catalog feature, with results saved under `benchmark/reports/`.

### Loading Notes

- Load only the routed reference. `system-map.md` is the one that always loads.
- The catalog and the playbook are for reviewing and testing the skill. A request about meetings never loads them.
