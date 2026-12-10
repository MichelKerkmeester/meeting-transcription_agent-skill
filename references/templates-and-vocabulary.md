---
title: "Muesli Notes, Templates and Vocabulary"
description: "How to rewrite a meeting's notes, the two Barter templates and how to restore or change them, and the custom vocabulary with its matching rules."
trigger_phrases:
  - "rewrite meeting notes"
  - "barter meeting template"
  - "muesli custom words"
  - "add a word to muesli dictionary"
importance_tier: normal
contextType: implementation
version: 1.0.0.0
---

# Muesli Notes, Templates and Vocabulary

Notes are written per meeting through the CLI. Templates and custom words live in `config.json`.

---

## 1. OVERVIEW

### Purpose

Changes notes, templates and vocabulary without breaking the app's view of them or exposing the keys in `config.json`.

### When to Use

"Rewrite the notes of X", "tick off that action item", "change the Barter template", "Muesli keeps writing Michelle", or after a reset that lost the templates.

---

## 2. NOTES

- `muesli-cli meetings update-notes ID --file notes.md` replaces the whole summary (`formatted_notes`). Start from `formattedNotes` in `muesli-cli meetings get ID` and change only what was asked.
- The operator's written notes (`manual_notes`) have no CLI path; change them per `data-model.md` with Muesli closed, or leave them to the operator.
- Keep the `## ` sections of the template the meeting uses. Never put the transcript in the notes, and never edit `raw_transcript`.
- Muesli can also regenerate the summary in the app (pick a template, then summarize). That replaces the whole summary; the operator does it, or asks for it. Written notes are kept.

---

## 3. TEMPLATES

| Template | Id | Sections |
|---|---|---|
| **Barter Meeting** (default) | `7B1E6A52-3C4D-4E8F-9A10-BA57E2000001` | Meeting Summary, Key Discussion Points, Decisions Made, Action Items, Notable Quotes, Meeting Feedback, Sentiment & Tone, Notes for Slack |
| **Barter Daily** | `7B1E6A52-3C4D-4E8F-9A10-BA57E2000002` | Meeting Summary, Progress Updates, Blockers, Decisions Made, Action Items, Notes for Slack |

Both were shaped on the sections the operator used in Biscotti. Muesli shows them as "Custom" in `muesli-cli skills list`. The snapshot in [`../assets/config-snapshot/meeting-templates.json`](../assets/config-snapshot/meeting-templates.json) holds the exact prompts.

To change or restore them, with Muesli closed:
1. Copy `config.json` to `config-backup-<date>.json`.
2. Replace the matching entries of `custom_meeting_templates` (keyed by `id`) and, when needed, `default_meeting_template_id`. Leave every other key untouched.
3. Write to a temporary file, parse it back, then move it over `config.json` and keep mode `600`.
4. Relaunch and confirm both names in `muesli-cli skills list`; update the snapshot.

---

## 4. VOCABULARY

Muesli applies `custom_words` to dictation and to `muesli-cli transcribe --dictionary`: an exact match first, then Jaro-Winkler similarity at the entry's `matching_threshold` (0.70 to 0.95). Each entry is `{id, word, replacement?, matching_threshold}`.

**It does not apply them to meeting transcripts.** On 2026-12-01 meetings 134 to 141 held "Michelle" 28 times despite the Michelle to Michel entry, while the CLI with `--dictionary` corrected the same audio. Upstream issue #414 asks for the dictionary in meetings. Until it lands, a meeting gets the vocabulary through a reading copy and a summary review ([`improving-meetings.md`](./improving-meetings.md) §4 and §6).

| Rule | Why |
|---|---|
| Use 0.95 for names and short words | At looser thresholds a short first name could swallow ordinary words |
| Add a replacement only for a mishearing seen in real transcripts | "Michelle" for Michel appeared 80 times. A misheard colleague name waited for the operator's word before its entry (2026-12-01) |
| Phrases are fine | `Barton Managed` → `Barter Managed`, `Bart Deals` → `Barter Deals` |

The snapshot in [`../assets/config-snapshot/custom-words.json`](../assets/config-snapshot/custom-words.json) holds the 15 product and brand entries. The 20 entries for colleagues' names stay out of the repository, and the names in this file are stand-ins. Add one the same way as a template change, with a new UUID, then update the snapshot. An entry changes future dictation and CLI output only; it never rewrites a stored transcript. An entry may carry `added_at`, an ISO 8601 UTC time such as `2026-12-05T16:00:00Z`, and `tags`, a list of labels, and Muesli's Dictionary screen sets both.

With the fork build's `muesli-cli dictionary` commands, an agent checks a word with `muesli-cli dictionary list --query T` and tries it on a text or a meeting with `muesli-cli dictionary apply`, which saves nothing. It changes words only through the rule of [`cli-capabilities.md`](./cli-capabilities.md) §6: `--dry-run` first, then the write on the operator's yes for that change.

---

## 5. VOCABULARY REVIEW

Run it weekly or when a name keeps coming out wrong.

1. Count the misses: `python3 -I scripts/vocabulary.py scan --from MON --to DAY`. It reads the database read-only and lists every entry whose misheard form still appears, per meeting, in transcripts and summaries. Add `--term SPELLING` for each suspected new mishearing, such as a name from the summaries' hedges or the people list.
2. Sort each hit:
   - **Covered entry, still in meetings**: expected, because the app skips meetings. Fix the summaries that matter through [`improving-meetings.md`](./improving-meetings.md) §6; add nothing.
   - **New mishearing seen in two or more meetings**: propose an entry with a replacement, 0.95 for names and short words.
   - **A spelling that may be a real person**: ask the operator before any entry, as was done for a misheard colleague name on 2026-12-01.
3. Show the operator the proposed entries with their counts. On a yes, add them per §4 with Muesli closed, update `assets/config-snapshot/custom-words.json`, and record the change.

`scan` and `export` never write `config.json`; the export holds `word`, `replacement` and `matching_threshold` only.

