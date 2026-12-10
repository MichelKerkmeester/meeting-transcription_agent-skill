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
6. Match a failure by its code. `not_found` exits 3 for a missing ID. `invalid_input` exits 4 for a bad option or an unsafe path. `database_unavailable` exits 5 when the database is not there, and `database_error` exits 6 when a database operation fails. A dictionary write adds `config_changed`, exit 7, and `config_overwritten`, exit 8 (§6).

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
| `speakers people [--query TEXT] [--limit N]` | The people of the library: `personID`, `displayName`, `identifierOnly` and `voiceSamples`, the count of confirmed voice samples. A name that is only an address or a number is left out. `--query` matches the start of a name, and `--limit` runs from 1 to 100 and defaults to 50. Read-only. Needs the fork build with `cli-speaker-assignment`; see §5 | Allowed |
| `speakers show ID` | The speaker labels of one meeting: `label`, `route`, `lineCount`, the applied `personID` and `name`, `source` (`user` or `voice`), `locked`, `suggestions` with `score`, `confidence` (`high`, `medium` or `low`) and `batchID`, and the `rejected` people. Read-only | Allowed |
| `speakers assign ID --label L --person P [--route R] [--dry-run]` | Names a numbered label that has no name: locks it and makes its voice teaching evidence, as the app's label menu does. `P` is a person id or one exact name. A named label is refused with a pointer to `rename` | Ask first: `--dry-run`, then the write on the operator's yes for that change (§5) |
| `speakers rename ID --label L --person P [--route R] [--dry-run]` | Moves a named label to another person. A label with no name is refused | Ask first, as `assign` |
| `speakers clear ID --label L [--route R] [--dry-run]` | Removes the name, and the label's voice stops teaching. The undo of `assign` and `rename` | Ask first, as `assign` |
| `speakers accept ID --label L [--person P] [--route R] [--dry-run]` | Turns the suggestion on a label into a locked user name and keeps its batch id. `--person` picks one of several suggestions | Ask first, as `assign` |
| `speakers reject ID --label L [--person P] [--route R] [--dry-run]` | Records that the label is not that person and removes the person's suggestion or name from it, so the matcher stops proposing them there. No undo command of its own; see §5 | Ask first, as `assign` |
| `speakers review run [--limit N] [--allow-download] [--dry-run]` | Listens again to the kept recordings of meetings that hold no voice sample and stores suggestions as one batch. Names nothing. One progress line per meeting on stderr. Ctrl-C during the review removes every row it wrote and exits 130. An interrupt that lands after the review finished also exits 130 but keeps the batch, so read `cancelled` and `batchID` in the output. `--limit N` keeps the newest N meetings | Ask first. `--dry-run` is allowed: it only counts the meetings and the audio. `--allow-download` asks first on its own |
| `speakers review list` | Review batches, newest first: `batchID`, `startedAt`, `meetingIDs`, `voicePrints`, `suggested`, `applied`. Lists the reviews of the People page too. Read-only | Allowed |
| `speakers review show BATCH` | The name rows of one batch with `meetingID`, `meetingTitle`, `label`, `state`, `personID`, `name`, `score` and `confidence`. Read-only | Allowed |
| `speakers review accept BATCH [--dry-run]` | Accepts every undecided suggestion of the batch, one by one, and names the result of each | Ask first, as `assign` |
| `speakers review reject BATCH [--dry-run]` | Rejects every undecided suggestion of the batch | Ask first, as `assign` |
| `speakers review undo BATCH [--dry-run]` | Removes the batch: its voice samples, its suggested and accepted names and the rejections made on its labels since it began. Has no undo | Ask first, as `assign` |
| `dictionary list [--query T] [--tag T \| --untagged] [--replacement with\|plain] [--threshold strict\|standard\|loose] [--sort newest\|oldest\|az\|za] [--limit N]` | The words of `config.json` as the Dictionary screen shows them, with its search, filters and order: `id`, `word`, `replacement`, `thresholdPercent`, `tags` and `addedAt`, then `shown`, `total`, `countLabel` and `tagCounts`. `--query` matches the text or the replacement, case and accents ignored. `--limit` cuts the list, and the counts still cover every match. Read-only. Needs the fork build with `cli-dictionary`; see §6 | Allowed |
| `dictionary show WORD` | One word, found by its id or by its text with case and runs of spaces ignored. Two stored words with that text are refused with both ids. Read-only | Allowed |
| `dictionary add WORD... [--replacement T] [--threshold 70-95] [--tag T]... [--dry-run]` | Adds words, at 85 percent unless `--threshold` says otherwise. A word already present is refused with a pointer to `edit`, and a threshold outside 70 to 95 is refused, never clamped | Ask first: `--dry-run`, then the write on the operator's yes for that change (§6) |
| `dictionary edit WORD... [--replacement T \| --clear-replacement] [--threshold 70-95] [--add-tag T]... [--remove-tag T]... [--rename T] [--dry-run]` | Changes words found by id or text and keeps their ids and added dates. `--rename` takes one word and refuses a text another word has | Ask first, as `add` |
| `dictionary remove WORD... [--dry-run]` | Removes words found by id or text | Ask first, as `add` |
| `dictionary import FILE [--dry-run]` | Merges a portable array or a Muesli `config.json` as the Dictionary screen's import does. `importSummary` holds `addedCount`, `updatedCount`, `skippedCount` and `adjustedThresholdCount`: unlike `add`, the import clamps a threshold outside the range and counts it | Ask first, as `add` |
| `dictionary export [--output NEW-FILE] [--dry-run]` | The Dictionary screen's portable JSON array, written to a new file, or returned in `data.words` without `--output`. Never overwrites a file and never changes `config.json` | Allowed to `data.words` or a new file in `$TMPDIR` |
| `dictionary apply (--text T \| --stdin \| --meeting ID) [--only-changed]` | Runs the dictionary over a text or a stored transcript, line by line, and lists each replacement. Saves nothing; see §6 | Allowed |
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

## 5. SPEAKER ASSIGNMENT

The `speakers` commands come with the fork feature `cli-speaker-assignment`. Run `muesli-cli speakers --help` before relying on them: a build without the feature has no `speakers` command. They read and write the same speaker tables as the app, through the app's own rules. The procedure for naming the speakers of past meetings is in [`improving-meetings.md`](./improving-meetings.md) §5.

1. **Read first.** Run `speakers people` and `speakers show ID`, or `speakers review list` and `speakers review show BATCH`, before any write, and show the operator what the labels hold.
2. **Dry run first.** Every write takes `--dry-run`. It reads the label or the batch, prints `before` and `after`, or what it would accept, reject or remove, and writes nothing.
3. **A write only on the operator's yes for that change.** A yes for one label or one batch does not cover another. A write prints `before`, `after` and the exact `undo` command: keep it in the chat. The printed `undo` carries no `--db-path` or `--support-dir`, so add them when the write used them.
4. **Names may appear, voice data never.** Output carries names, person ids, labels, scores and a confidence word, and they may appear in the chat. Voice prints, vectors, addresses and audio paths never appear: the commands do not print them, and a name that is only an address or a number is left out. Names stay out of tracked files.
5. **The review names nothing.** Every row `speakers review run` stores is a suggestion. A name lands only through `speakers accept`, `speakers review accept`, `speakers assign` or the app. `review run` needs voice memory on and the speaker model on this Mac. `--allow-download` lets it download the model, a download that carries no meeting content, and it asks first like any download.
6. **The review undo time rule.** A rejection row carries no batch id, so `speakers review undo` removes the rejections made on the labels of the batch at or after the batch began. Its cost: a rejection the operator made later on one of those labels, in the app or with `speakers reject`, goes too. That only lets the matcher propose that person on that label again, and no name is written. `review undo` has no undo.
7. **`reject` has no undo command.** `speakers assign` to the same person, the line `reject` prints as `undo`, clears the rejection and names the label. When the label holds another person's name, `assign` refuses, and only `speakers rename` to the rejected person clears the rejection, which also changes the name.
8. **While Muesli runs.** Each write is one store transaction that waits up to 5 seconds for a lock, then posts the notice `com.muesli.speakerNamesChanged`. The running app relays it, so an open meeting view and the People page read again. The commands therefore write while Muesli runs, as the app's own menu does. `AGENTS.md` says a database write other than `meetings update-notes` waits until Muesli is closed and a dated backup exists. Whether that boundary changes for these commands is the operator's open call ([`history-and-open-items.md`](./history-and-open-items.md) §2). Until the operator answers, the boundary in `AGENTS.md` stands: name it when asking for the yes, and follow the answer on closing Muesli and taking a dated backup first.

---

## 6. DICTIONARY

The `dictionary` commands come with the fork feature `cli-dictionary`. Run `muesli-cli dictionary --help` before relying on them: a build without the feature has no `dictionary` command. They read and write `custom_words` in `config.json` of the support folder, through the Dictionary screen's own rules. The `--dictionary` file of `transcribe` is a separate path, in the Dictionary part of §4. Which words deserve an entry is in [`templates-and-vocabulary.md`](./templates-and-vocabulary.md) §4 and §5.

1. **Read first.** Run `muesli-cli dictionary list --query T` or `muesli-cli dictionary show WORD` before any write, and try a candidate word with `muesli-cli dictionary apply --text "..."` or `--meeting ID --only-changed`. Reads and `apply` need no yes. The words can hold colleague names: they may appear in the chat, never in a tracked file.
2. **Dry run first.** Every write, `add`, `edit`, `remove` and `import`, takes `--dry-run`. It prints `added`, `updated` with each word's `before` and `after`, `removed`, and the whole list `before` and `after`. It writes nothing and makes no backup. Show the operator that change.
3. **A write only on the operator's yes for that change.** Run `--dry-run` first, then the same command without it only on the operator's yes for that change. A yes for one change does not cover another.
4. **What a write prints.** `written`, `configPath`, `backupPath`, the copy of `config.json` from before the command, and `verified`, true only when the file was read back holding `after`. Also `muesliRunning`, `noticePosted`, `retried` and `retryBackupPath`. Keep `backupPath` in the chat, and report a write as done only with `verified: true`. After a confirmed write `dictionaryState` is `stored` and `usesBuiltInDefault` is false. A change that changes nothing writes nothing, makes no backup and says "This changes no word, so nothing was written." in `meta.warnings`.
5. **How the write stays safe.** Only the bytes of `custom_words` change, and every other key, the API keys included, keeps its exact bytes. The command first makes the dated backup `config-backup-<yyyy-MM-dd-HHmmss>.json` beside `config.json` with mode 0600, adds `-2` or `-3` for another write in the same second, and never overwrites a backup. It replaces `config.json` atomically, mode 0600, only when the file still holds the bytes it read. It then posts `com.muesli.dictionaryChanged` for immediate delivery, so a menu-bar Muesli that is not the active app still takes it in at once, and a running Muesli reloads its dictionary, so the app's next save of any setting carries the new words. A Muesli that is starting reads the file once more when its relay starts, so a write during its launch is kept too. When Muesli runs, the command waits 1.5 seconds, reads the file again and writes once more on a miss or a file it cannot read back (`retried: true`). A retried `import` reports the counts of the merge it wrote the second time. With Muesli closed there is no wait.
6. **`config_changed`, exit 7.** `config.json` changed between the read and the swap. Nothing was written and no backup is left. Run the command again: it reads the file as it is now. When the dictionary itself changed in between, run `--dry-run` again and show the operator the new change.
7. **`config_overwritten`, exit 8.** A running Muesli saved its own copy over the change twice, so the change is not in `config.json`. The message names the backup from before the command and the file Muesli left before the second write, and the folder that holds them, which is the folder of the file `config.json` points to when it is a link. The fix is "Close Muesli, then run the command again.": ask the operator to close Muesli, then run it.
8. **A failure after the first write.** Any other failure once the first write landed keeps its own code and fix, and its message starts "This change was written to config.json once and then not found in it when the file was checked." and names the first backup and its folder, then the step that failed. `config.json` may then hold neither the old list nor the change: run `muesli-cli dictionary list`, show the operator what it holds and name the backup before anything else. A failed second write also names its own backup, and a file that cannot be read back after the second write is reported with both backups and its cause, never as a Muesli save.
9. **Restore a backup.** With Muesli closed, copy the `config-backup-*.json` that `backupPath` names over `config.json` in the same folder and keep mode 0600. Reopen Muesli, or run `muesli-cli dictionary list` to check. The backup is the whole file, so a setting changed after it goes back too. A restore is a settings change and waits for the operator's yes.
10. **`apply` saves nothing.** It runs the dictionary over the text line by line, as Muesli runs it over a meeting transcript, and keeps each timestamp and speaker label. Each replacement lists `line`, `heard`, `entry`, `entryID`, `written`, `similarity`, `kind` (`exact` or `fuzzy`) and `changesText`, and `text` holds the result. `--only-changed` leaves out the matches that change nothing. `--text` and `--stdin` drop a leading byte order mark and read CRLF and CR line breaks as LF, so each line keeps its number and label. Standard input that is not UTF-8 is refused with `invalid_input`, and one line break at the end adds no line to `lineCount`. `--meeting` on a file that is not a Muesli library fails with `database_error`, exit 6. Neither `config.json` nor the meeting changes.
11. **Export never overwrites.** `export --output` writes a temporary file in the target's folder and moves it into place only when nothing is there, so it refuses a path that exists, a link that points nowhere included, and never leaves a partial file or changes `config.json`. A folder, a path ending in a slash, a missing, wrong or unwritable folder, a name over 255 bytes and a path of 1024 bytes or more are refused too, all with `invalid_input`, and `--dry-run` refuses each of them with the message the real run gives. A stored dictionary that does not decode refuses `--output`, dry run or not, so no file holds the built-in default as if it were the dictionary. The file holds the words, names included, so write it under `$TMPDIR`, never into this repository.
12. **The built-in default list.** With no `custom_words` key, Muesli shows its built-in default, the one word `muesli`: `dictionaryState` is `absentKey`, `usesBuiltInDefault` is true and `meta.warnings` says so. The first write stores that word with its change and says so in `meta.warnings`, and an add of a word the default holds is refused with a fix that names the word in single quotes, not the default's id, which changes on every read. A stored value that does not decode, `undecodable`, also shows the default, and every write is refused with `invalid_input` until a backup is restored. `show` of a word the default lacks is refused the same way, not reported as `not_found`.
13. **Other refusals.** Every `dictionary` command exits with the code of its refusal, never 1. `invalid_input`, exit 4: a blank word, a blank tag in `list --tag`, `edit --add-tag` or `edit --remove-tag`, a word already present, a threshold outside 70 to 95, `--rename` on more than one word or onto another word, no change flag, `--replacement` with `--clear-replacement`, a bad import file, a refused export output, or a call the parser refuses, such as an unknown flag or a value of the wrong type, with the fix "Run `muesli-cli spec` for valid usage.". `not_found`, exit 3: an unknown word or id, a missing `config.json` or a missing import file, and the fix of an unknown word names `muesli-cli dictionary list` for the ids and `--query` for a word's text. `list --tag` and `edit --remove-tag` match a tag with case and runs of spaces ignored, as `--add-tag` stores it. Read `error.fix`.
14. **While Muesli runs.** The dictionary commands write while Muesli runs, with their own dated backup. `AGENTS.md` still says a settings change waits until Muesli is closed and a dated backup exists. Whether that boundary changes for these commands is the operator's open call ([`history-and-open-items.md`](./history-and-open-items.md) §2), and amending `AGENTS.md` is the operator's to do. Until the operator answers, the boundary in `AGENTS.md` stands: name it when asking for the yes, and follow the answer on closing Muesli first.

---

## 7. WHAT THE CLI CANNOT DO

It cannot change the operator's written notes, a transcript, a title, participants, a folder, a meeting's folder or a setting other than the dictionary (§6), and it cannot re-transcribe a stored meeting in place. Those paths are in [`system-map.md`](./system-map.md) §6. Re-transcribing in the app replaces the transcript and regenerates the summary, so it waits for the operator's yes; [`improving-meetings.md`](./improving-meetings.md) §4 has the route a session can drive.
