---
title: "sk-muesli-meetings: Feature Catalog"
description: "Unified reference combining the complete feature inventory and current-reality reference for the sk-muesli-meetings skill."
trigger_phrases:
  - "sk-muesli-meetings feature catalog"
  - "muesli meetings features"
  - "what can the muesli skill do"
last_updated: "2026-12-08"
version: 1.1.0.0
---

# sk-muesli-meetings: Feature Catalog

This document combines the current feature inventory for the `sk-muesli-meetings` skill into a single reference. The root catalog acts as the skill-level directory: it summarizes each capability area, describes what the skill does today and points to the per-feature files that carry the implementation and validation anchors.

---

## 1. OVERVIEW

Use this catalog as the canonical inventory for what the skill does with the operator's Muesli library. The sections group the skill by capability area: operations that read the library, filing that moves meetings between folders, notes and templates that change what Muesli writes, the safety rules that hold across all of them, and improvement workflows for a meeting, the vocabulary and the folder tree. Each feature links to its per-feature file. Each per-feature file links to the playbook scenarios that check it in [`../manual-testing-playbook/manual-testing-playbook.md`](../manual-testing-playbook/manual-testing-playbook.md).

---

## 2. OPERATIONS

### Library status check

#### Description

A read-only check that reports whether Muesli, its library, its recordings, its folders, its templates and its privacy settings are as the operator set them up.

#### Current Reality

`scripts/status.sh` prints one `ok` or `FAIL` line per area and exits 0 only when no line fails. It opens the database read-only, reads named settings from `config.json` and never prints a key. Every session runs it before a change and again after.

#### Source Files

See [`operations/library-status-check.md`](operations/library-status-check.md) for full implementation and test file listings.

---

### Meeting recaps

#### Description

Daily and weekly recaps built from the meetings' notes and written notes, without Muesli's Time Turner screen capture.

#### Current Reality

`scripts/collect_meetings.py` gathers the meetings of a date range, person or folder with their recap sections and the operator's written notes. The session then writes the recap in the order `references/recaps-and-actions.md` sets: headline, decisions, the operator's action items, two lines per meeting and loose ends.

#### Source Files

See [`operations/meeting-recaps.md`](operations/meeting-recaps.md) for full implementation and test file listings.

---

### Open action items

#### Description

A roll-up of the unticked action items across a period, grouped by owner, with the meeting each one came from.

#### Current Reality

`collect_meetings.py --open-actions` returns the unticked `- [ ]` lines from each summary's Action Items section and from the operator's written notes. It drops meetings that have none. Items from written notes carry the label `(written notes)`.

#### Source Files

See [`operations/open-action-items.md`](operations/open-action-items.md) for full implementation and test file listings.

---

### Setup to-do list

#### Description

The operator's open items and the settled decisions of the setup, read from the history reference when the to-do list is asked for.

#### Current Reality

A request for the to-do list is answered from `references/history-and-open-items.md`: the open items of its section 2 and the settled decisions of its section 3. An item is ticked or removed only on evidence or the operator's word. Meeting action items are a separate roll-up.

#### Source Files

See [`operations/setup-to-do-list.md`](operations/setup-to-do-list.md) for full implementation and test file listings.

---

## 3. FILING

### Filing rules

#### Description

The operator's standing rules for which folder a meeting belongs in, applied in a fixed order, with the edge cases that need a question instead of a move.

#### Current Reality

`references/filing.md` holds the ordered rules, from Communities first through the strategy person rule and the Daily subfolders to Random last. The session reads the live folder tree before filing because the operator renames folders. It asks when a meeting matches two rules or names a person only in its title.

#### Source Files

See [`filing/filing-rules.md`](filing/filing-rules.md) for full implementation and test file listings.

---

### Guarded folder move

#### Description

The one write path for moving meetings between folders, which Muesli's CLI cannot do.

#### Current Reality

`scripts/move_meetings.py` refuses while Muesli runs against the live library, checks the schema columns it writes, resolves the target folder and the meeting ids, backs up the database and then moves the meetings in one transaction. It reads every id back and fails with the restore steps when one did not land. `--dry-run` shows the plan and writes nothing.

#### Source Files

See [`filing/guarded-folder-move.md`](filing/guarded-folder-move.md) for full implementation and test file listings.

---

### Post-meeting filing hook

#### Description

Muesli runs a script after each meeting that files it by the standing rules, or leaves it unfiled when the rules cannot decide.

#### Current Reality

Muesli starts `scripts/file_new_meeting.py` with the meeting id on stdin. The script files a meeting that has no folder by the rules of `references/filing.md` §2: Communities by title, the strategy person by participant list, then the title patterns of rules 3 to 10. A title naming the strategy person without them taking part, and anything rule 11 would catch, stays unfiled for a reading. Each decision is a line in `meeting-hook-filing.jsonl` beside the database.

#### Source Files

See [`filing/post-meeting-hook.md`](filing/post-meeting-hook.md) for full implementation and test file listings.

---

### Notes export tree

#### Description

Each meeting's notes export sits in a folder under `meeting-notes/` that mirrors its folder in Muesli, in Muesli's own export format.

#### Current Reality

`scripts/export_notes.py --all` writes every meeting's export into its mirrored folder, with unfiled meetings at the top level, and removes older copies. The post-meeting hook starts `--wait-for ID` in the background, which moves Muesli's new flat export into place. A file whose header names no meeting, or several, stays where it is and is reported.

#### Source Files

See [`filing/notes-export-tree.md`](filing/notes-export-tree.md) for full implementation and test file listings.

---

## 4. NOTES AND TEMPLATES

### Notes editing

#### Description

Changes to a meeting's notes that keep the rest of the document intact, with the summary and the operator's written notes handled by different paths.

#### Current Reality

The summary (`formatted_notes`) changes through `muesli-cli meetings update-notes`, which replaces the whole document, so the session starts from `formattedNotes` in `muesli-cli meetings get ID` and changes only the asked line. The written notes (`manual_notes`) have no CLI path. The session asks the operator to change them in the app. With the operator's go-ahead, it writes them with Muesli closed and a backup taken.

#### Source Files

See [`notes-and-templates/notes-editing.md`](notes-and-templates/notes-editing.md) for full implementation and test file listings.

---

### Templates and vocabulary

#### Description

The Barter meeting templates and the custom vocabulary that shape what Muesli writes, kept with a snapshot for restoring after a reset.

#### Current Reality

`config.json` holds the Barter Meeting template as the default and the Barter Daily template, plus the custom words that correct names and product terms Muesli mishears. `assets/config-snapshot/` keeps a copy of both without any key. A change to either needs Muesli closed and a backup of `config.json`. Muesli applies custom words to dictation and to `muesli-cli transcribe --dictionary`, not to meeting transcripts (upstream issue #414).

#### Source Files

See [`notes-and-templates/templates-and-vocabulary.md`](notes-and-templates/templates-and-vocabulary.md) for full implementation and test file listings.

---

## 5. SAFETY

### Privacy and secrets

#### Description

The rules that keep API keys, meeting content and screen capture under the operator's control.

#### Current Reality

The session reads named settings only and never prints `config.json` or a key. Meeting content, names and email addresses stay in the chat, Muesli and the private folder. Time Turner and iCloud sync stay off unless the operator says yes. The post-meeting hook may run `scripts/file_new_meeting.py` only, and notes may auto-export only to `meeting-notes/`. `status.sh` fails otherwise.

#### Source Files

See [`safety/privacy-and-secrets.md`](safety/privacy-and-secrets.md) for full implementation and test file listings.

---

### Library protections

#### Description

What a session never does to the library, and when a write to the database or the settings has to wait.

#### Current Reality

A session never edits a transcript, deletes a meeting or a recording, or creates, renames or deletes a folder. A database write other than `muesli-cli meetings update-notes`, and a settings change, wait until Muesli is closed and a dated backup exists. The post-meeting filing hook is the one exception for the folder of an unfiled meeting.

#### Source Files

See [`safety/library-protections.md`](safety/library-protections.md) for full implementation and test file listings.

---

## 6. IMPROVEMENT

### CLI capability reference

#### Description

Every muesli-cli command, transcription model and dictionary format, with this setup's verdict for each.

#### Current Reality

`references/cli-capabilities.md` lists all 20 commands the installed `muesli-cli spec` prints, the JSON envelope and error fields, the 24 models `transcribe --help` names and both dictionary formats. Each command is allowed, ask first or off by decision: `--save-meeting`, `--summarize` and `model-terms --accept` wait for the operator, and the Time Turner and captures commands never run. The installed `spec` outranks the file.

#### Source Files

See [`improvement/cli-capabilities.md`](improvement/cli-capabilities.md) for full implementation and test file listings.

---

### Improving one meeting

#### Description

Check a recorded meeting, get a corrected reading of its audio, compare models, name speakers on evidence and review the summary, without editing the stored transcript.

#### Current Reality

`references/improving-meetings.md` holds five workflows. The check reads notes state, speaker labels, doubled lines, vocabulary misses and summary hedges. A reading copy transcribes the saved recording with the exported dictionary into `$TMPDIR`. A model comparison runs candidates on a clip. Speaker names go into the summary only where the transcript ties a line to a person. The summary review saves the original, writes through `update-notes` and reads it back.

#### Source Files

See [`improvement/meeting-improvement.md`](improvement/meeting-improvement.md) for full implementation and test file listings.

---

### Vocabulary review

#### Description

Counts where misheard names still appear across meetings and turns new ones into proposed custom words, with the app's real reach stated.

#### Current Reality

`scripts/vocabulary.py scan` opens the library read-only and counts each custom word's misheard form, plus any `--term` candidate, per meeting in transcripts and summaries. `export` writes the key-free dictionary. `references/templates-and-vocabulary.md` §5 sorts the hits: covered entries still in meetings because the app skips them, new mishearings to propose, and spellings that may be real people to ask about.

#### Source Files

See [`improvement/vocabulary-review.md`](improvement/vocabulary-review.md) for full implementation and test file listings.

---

### Folder structure review

#### Description

Checks whether the folder tree still fits the library and proposes folder, rule and move changes for the operator.

#### Current Reality

`references/filing.md` §4 reads the tree and counts, lists recurring series with the folders they sit in, and looks for series without a rule, strays, empty folders, an overfull `Random` or folder, and rules that name a missing folder. The output is three lists for the operator: folder changes in the app, rule changes and moves. Nothing changes before the operator answers.

#### Source Files

See [`improvement/structure-review.md`](improvement/structure-review.md) for full implementation and test file listings.

---
