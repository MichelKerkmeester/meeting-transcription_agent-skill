---
title: "Muesli CLI Capabilities"
description: "Every muesli-cli command an agent can run on this Mac, its output contract, the transcription models and dictionary formats, and whether this setup allows, asks first or keeps it off."
trigger_phrases:
  - "muesli cli commands"
  - "what can muesli-cli do"
  - "muesli transcription models"
  - "muesli-cli transcribe dictionary"
importance_tier: important
contextType: implementation
version: 1.0.1.0
---

# Muesli CLI Capabilities

The full contract of the bundled `muesli-cli`, checked against Muesli 0.8.6 on 2026-12-01. The installed binary's `spec` outranks this file.

---

## 1. OVERVIEW

### Purpose

Tells an agent what the CLI can do, what it returns, what each command risks and whether the operator's setup allows it. The system map keeps only the everyday commands; this reference holds the rest.

### When to Use

A question about a CLI command, a transcription model, a dictionary file, dictations, Muesli's own templates, or before using any option the system map does not name.

---

## 2. RESOLVE AND CHECK

1. The binary is `/Applications/Muesli.app/Contents/MacOS/muesli-cli`; it is not on `PATH`. Never trust a similarly named command without `muesli-cli info`.
2. Run `muesli-cli spec` before relying on an option from this file. A Muesli update can add, rename or drop commands and models.
3. Read the result, not the exit code. Data commands print a JSON envelope: `ok`, `command`, `data`, `meta`. A failure sets `ok: false` with `error.code`, `error.message` and often `error.fix`. Read `meta.warnings` before trusting `data`.
4. `transcribe` prints plain text unless `--format json` or `--format markdown` is given, and writes progress lines such as `[muesli-cli] model ready` to stderr.
5. Every command takes `--db-path` and `--support-dir`, and the environment variables `MUESLI_DB_PATH` and `MUESLI_SUPPORT_DIR` do the same job. A flag wins over a variable, and a variable wins over the default support folder. Use one only when the default folder is not the library you mean.
6. Match a failure by its code. `not_found` exits 3 for a missing ID. `invalid_input` exits 4 for a bad option or an unsafe path. `database_unavailable` exits 5 when the database is not there, and `database_error` exits 6 when a database operation fails.

---

## 3. COMMANDS

Verdicts for this setup: **Allowed** runs when the request needs it. **Ask first** waits for the operator's yes. **Off by decision** never runs.

| Command | What it does | Verdict here |
|---|---|---|
| `spec` | All commands, usage and examples as JSON | Allowed |
| `info [--db-path P] [--support-dir D]` | Resolved support folder and database path | Allowed |
| `meetings list [--limit N] [--folder-id ID]` | Recent meetings: `id`, `title`, `startTime`, `durationSeconds`, `wordCount`, `folderID`, `notesState`. No date or text filter; use `scripts/collect_meetings.py` for ranges | Allowed |
| `meetings get ID` | One full meeting: `rawTranscript`, `formattedNotes`, `manualNotes`, `notesState`, `calendarEventID`, `micAudioPath`, `systemAudioPath`, `savedRecordingPath`, template fields | Allowed |
| `meetings search QUERY [--limit N] [--from ISO] [--until ISO]` | Finds meetings whose title, notes or transcript hold every word of QUERY in any order. A part in double quotes stays one phrase. Returns `id`, `title`, `startTime` and `excerpt`, a full title match first and then the newest. `--limit` runs from 1 to 50 and defaults to 10. Read-only: it opens the database read-only, writes nothing and never builds the index. Before the app has built the index it fails with `not_found` and the fix "Open Muesli once so it builds the index, then retry." A `--db` path with no file fails with `database_unavailable`, the message "No Muesli database exists at <path>." and the fix "Check the --db path, or open Muesli once so it creates the library." Needs the fork build with patch 0005 | Allowed |
| `meetings update-notes ID (--file P \| --stdin)` | Replaces the summary (`formattedNotes`) only. Never touches `rawTranscript` or `manualNotes` | Allowed on request, after saving the original |
| `dictations list [--limit N]` | Recent dictations | Allowed |
| `dictations get ID` | One dictation: `rawText`, `appContext`, `timestamp`, `durationSeconds` | Allowed |
| `transcribe FILE [options]` | Transcribes a local mp3, mp4, m4a or wav with a bundled local model; see §4 | Allowed to stdout or `$TMPDIR` |
| `transcribe ... --save-meeting [--title T]` | Stores the result as a new imported meeting, with `source = audio_import` | Ask first: it adds a meeting, and for a recording already in Muesli it makes a duplicate |
| `transcribe ... --summarize` | Writes notes with the configured summary backend (`claude_code`). A failed summary keeps the transcript and adds a warning. The ChatGPT session backend works in the app only and fails from the CLI | Ask first: the transcript goes to that backend |
| `skills list` | Muesli's chat skills and meeting templates, including the two Barter templates as `template-<id>` | Allowed |
| `skills get ID [--markdown]` | Full instructions of a skill or the prompt of a template. Reading installs and runs nothing | Allowed |
| `history sample --from ISO --until ISO [--sources S] [--query Q]` | Bounded evidence across sources with explicit UTC offsets. Screen history is always included and is empty here | Allowed with `--sources meetings,dictations` |
| `history read SOURCE ID` | Current text of a dictation, command, Quill, Cotypist or chat record | Allowed |
| `model-terms medasr [--accept]` | Shows MedASR's terms; `--accept` records acceptance on this Mac | Reading allowed. Off by decision for `--accept`: only the operator accepts terms |
| `time-turner history`, `time-turner search`, `time-turner get` | Screen history and OCR | Off by decision (2026-11-28, no screen capture) |
| `captures list`, `captures get`, `captures frames`, `captures zoom` | Vidshot screen recordings | Off by decision (2026-11-28) |

---

## 4. TRANSCRIBE

### Options

| Option | Effect |
|---|---|
| `--format text\|json\|markdown` | `json` adds `durationSeconds`, `wordCount`, `model`, `warnings`, `savedMeetingID`, `title` next to `transcript` |
| `--model NAME` | One of the models below; default `parakeet-unified` |
| `--dictionary PATH` | Applies a vocabulary to the result; see Dictionary |
| `--output PATH` | Writes the output to a file instead of stdout |
| `--save-meeting`, `--title`, `--summarize` | See §3; each asks first |

The CLI emits no speaker labels. A 70-second clip took under a second with `parakeet-unified` on 2026-12-01.

### Models

The installed help names 24: `parakeet-unified`, `parakeet-v3`, `parakeet-v2`, `parakeet-redux`, `phonon-2.5`, `parakeet-eou-320ms`, `sensevoice`, `qwen3-asr`, `nemotron35`, `apple-speech`, `medasr`, `cohere-transcribe`, `bodhan-core`, `bodhan-flex`, `bodhan-core-int8`, `bodhan-flex-int8`, `gemma4-e2b`, `gemma4-e4b`, `whisper-tiny`, `whisper-tiny-english`, `whisper-small`, `whisper-small-english`, `whisper-medium-english`, `whisper-large-turbo`.

What the app itself says about the ones that matter for English meetings with Dutch names:

| Model | The app's description |
|---|---|
| `parakeet-unified` | The app's recommended default; the dictation setting here |
| `parakeet-v3` | Fast, reliable dictation in 25 languages; the meeting setting here since 2026-12-02 |
| `parakeet-v2` | Quick, dependable, English only, the older Parakeet |
| `parakeet-redux`, `phonon-2.5` | Newer multilingual options |
| `whisper-large-turbo` | Whisper's strongest multilingual option, for mixed languages and difficult audio; slower |
| `apple-speech` | Apple's on-device model for macOS 26, designed for meetings, distant speakers and long recordings |
| `cohere-transcribe`, `nemotron35`, `qwen3-asr` | The app gates these on the macOS version. `cohere-transcribe` ran here on macOS 27.2.1 on 2026-12-01 |
| `medasr` | English medical dictation; needs Google's terms. Not for meetings |

The meeting model is a narrower list. Muesli's source allows only the Parakeet, Whisper, Bodhan, Phonon, Apple Speech and Nemotron models for meetings, so `cohere-transcribe` and `qwen3-asr` work through `transcribe` but not as the meeting setting, and the app switches an unsupported setting back on its next start.

Which is best for this library is measured, not assumed: compare on a clip per [`improving-meetings.md`](./improving-meetings.md) §4. Models that are not cached download on first use.

### Dictionary

`--dictionary` takes either a JSON array of `{word, replacement, matching_threshold}` or a config object with `custom_words`. Never pass `config.json`: it holds API keys. Export the key-free array with `python3 -I scripts/vocabulary.py export --output "$TMPDIR/muesli-dictionary.json"`. A dictionary file from the app's export can also carry `added_at` and `tags`, and the CLI ignores both.

Measured on 2026-12-01: the same clip read "Michelle" twice without the dictionary and "Michel" twice with it. The app does not apply custom words to meeting transcripts (upstream issue #414), so `transcribe --dictionary` is the one way to get them into a meeting's text.

---

## 5. WHAT THE CLI CANNOT DO

It cannot change the operator's written notes, a transcript, a title, participants, a folder, a meeting's folder or a setting, and it cannot re-transcribe a stored meeting in place. Those paths are in [`system-map.md`](./system-map.md) §6. Re-transcribing in the app replaces the transcript and regenerates the summary, so it waits for the operator's yes; [`improving-meetings.md`](./improving-meetings.md) §4 has the route a session can drive.
