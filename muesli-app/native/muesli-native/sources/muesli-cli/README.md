---
title: "muesli-cli: Command Surface for Local muesli Data"
description: "ArgumentParser commands that read the local muesli store and print JSON envelopes."
trigger_phrases:
  - "muesli cli command"
  - "muesli cli subcommand"
  - "json envelope"
  - "transcribe command"
version: 1.0.0.0
---

# muesli-cli: Command Surface for Local muesli Data

---

## 1. OVERVIEW

This folder holds the source of the `muesli-cli` executable. Every file here defines ArgumentParser commands. Most of them print a JSON envelope. `transcribe` prints text, markdown or JSON, and `model-terms` prints the agreement text.

`muesli-cli.swift` owns what every command shares. `CLIContext` resolves the support directory and the database path from `--db-path`, `--support-dir`, `MUESLI_DB_PATH` or `MUESLI_SUPPORT_DIR`. `emitSuccess` and `emitFailure` write `SuccessEnvelope` and `FailureEnvelope` with a `MetaBody`, and `CLIError` maps each failure to an error code and an exit code.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `muesli-cli.swift` | Defines `MuesliCLI` and its subcommand list, `CLIContext`, `CLIError`, the JSON envelopes, `GlobalOptions` and the `spec`, `info`, `meetings` and `dictations` commands. |
| `transcribe-command.swift` | Defines `TranscribeCommand`, `TranscribeModel`, `TranscribeOutputFormat`, `MuesliAudioTranscriptionPipeline` with its `AudioPreparing`, `AudioTranscribing` and `MeetingSummarizing` protocols, the per-model transcribers, `CLIWavReader`, `CLIWavWriter`, `CLISummaryConfig` and `CLISummaryClient`. |
| `time-turner-command.swift` | Defines `TimeTurnerCommand` with its `history`, `search` and `get` subcommands. These read the visual memory catalog and can write one capture screenshot to a new PNG file. |
| `captures-command.swift` | Defines `CapturesCommand` with its `list`, `get`, `frames` and `zoom` subcommands, and `CapturesReader`, which reads Vidshot capture bundles through `FeedbackCaptureStore`. |
| `history-command.swift` | Defines `HistoryCommand` with its `sample` and `read` subcommands, `SkillsCommand` with its `list` and `get` subcommands, `skillCatalog` and `historyDateEncoding`. |
| `model-terms-command.swift` | Defines `ModelTermsCommand`, which prints the MedASR agreement text and records acceptance when `--accept` is passed. |
| `speakers-command.swift` | Defines `SpeakersCommand` with its `people`, `show`, `assign`, `rename`, `clear`, `accept` and `reject` subcommands, the payloads `SpeakerShowPayload` and `SpeakerWritePayload`, and `SpeakerCLI`, which reads the people through the store's `searchMeetingPeople`, reads the labels of a meeting through `SpeakerRoster` and writes through `SpeakerAssignmentService`. `assign` and `rename` take `--create`, which turns a name nobody has into a new person and names the label after them in one store transaction through `DictationStore.confirmSpeakerAsNewPerson`, refuses an address or a phone number, reports an id-shaped value that names nobody as `not_found` and uses the person who already has the name. That transaction checks the name again and refuses with `invalid_input`, writing nothing, when the app added a person of that name after the command read the people. Adding the person to the meeting's people, and taking them out with the printed undo, writes the same participant rows as the app's own **Add person** and remove, so the app's chat triggers reset an automatic chat title that cites the meeting to "New chat" and drop a rolling summary that draws on it, as the app's **Add person** does. The printed undo does not bring them back. `clear` and `rename` take `--remove-person`, the id of the person the label holds, which in the same transaction removes that person from the meeting's people and deletes them only when nothing else refers to them. Otherwise the label write still goes ahead, the person is kept with their place in the meeting's people, `removedPerson` is `null` and a `meta.warnings` entry says why. A write prints `before`, `after`, `undo`, `undoNote`, `createdPerson` and `removedPerson`: `undo` is a command only when running it restores the label exactly, and otherwise it is `null` and `undoNote` says what no command restores. The undo of a create adds `--remove-person` with the new person's id. A write that removed a person has no undo, and a write that kept the person prints the undo of its label change, under the same exactness rule. A printed undo carries the `--db-path` and `--support-dir` the call was given. A write carries the name it read, with its source and lock, and fails with `invalid_input` when that name changed meanwhile. A write posts the cross-process speaker names notice, a store failure exits 6 with `database_error`, and a read-back that fails after a committed write leaves the success envelope with a warning. `failureContext` and `failureError` shape the failure envelope of every `speakers` call. |
| `speakers-review-command.swift` | Defines `SpeakersReviewCommand` with its `run`, `list`, `show`, `accept`, `reject` and `undo` subcommands. `run` drives `SpeakerBackfillService` over the kept recordings of older meetings and prints progress on stderr. `SpeakerReviewInterrupts` watches for Ctrl-C from the start of the command, which then ignores SIGINT until it exits, so a Ctrl-C before or during the review removes every row the run wrote and exit 130 always means nothing was kept. A run cancelled after its work began, and a run stopped by a store failure, post the cross-process speaker names notice so the running app reads again. A review's batch id starts with `review-`, and `list`, `show`, `accept`, `reject` and `undo` see only those batches. The run and decision payloads always print `undo` and `undoNote`, as `null` when they hold nothing, and the run also `batchID`. `accept` and `reject` print `review undo <batch>` only when they changed something, and every printed undo or recovery command carries the caller's `--db-path` and `--support-dir`. `withReviewStore` maps store failures outside the schema upgrade, so a failed upgrade stays the fix. `SpeakerReviewEnvironment` lets a test stand in a fake speaker model. |
| `dictionary-command.swift` | Defines `DictionaryCommand` with its `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply` subcommands, the payloads `DictionaryListPayload`, `DictionaryWritePayload`, `DictionaryExportPayload` and `DictionaryApplyPayload`, and `DictionaryCLI`, which reads and writes `config.json` through `DictionaryConfigFile`, filters and sorts through `DictionaryBrowser` and tries a text through `MeetingTranscriptDictionary`. A write makes a dated backup, posts the cross-process dictionary notice and reads the file back. `DictionaryWriteEnvironment` lets a test stand in the clock, the running app and the notice. |

---

## 3. HOW A COMMAND RUNS

```text
╭────────────────────────────╮
│ MuesliCLI                  │
│ muesli-cli.swift           │
╰──────────────┬─────────────╯
              ▼
╭────────────────────────────╮
│ subcommand in another file │
│ of this folder             │
╰──────────────┬─────────────╯
              ▼
╭────────────────────────────╮
│ CLIContext resolves paths  │
╰──────────────┬─────────────╯
              ▼
╭────────────────────────────╮
│ store or catalog read      │
╰──────────────┬─────────────╯
              ▼
╭────────────────────────────╮
│ emitSuccess or             │
│ emitFailure                │
╰────────────────────────────╯
```

The `MuesliCLI` configuration lists the top-level subcommands, and `specPayload()` supplies the usage strings and examples behind the `spec` command. `main()` sets `MLX_ENABLE_TF32` to 0 and parses the `captures`, `speakers` and `dictionary` verbs itself, so a parser error keeps the same command name and resolved paths as a runtime error, and a refusal prints the failure envelope with the exit status of its code instead of the library's plain error exit. `CapturesCommand.failureContext` builds that command name and context from the `list`, `get`, `frames` and `zoom` arguments. `SpeakersCommand.failureContext` builds the command name only from known subcommand names, such as `muesli-cli speakers review accept`, and never from the arguments, which can hold an address. When `--db-path` or `--support-dir` is given more than once, it takes the last one, the store the command opened, so `meta.dbPath` of the failure names that store. `SpeakersCommand.failureError` turns a parser or validation error into `invalid_input` with exit status 4 and the fix "Run `muesli-cli spec` for valid usage.", and hides a `--person`, `--query` or `--remove-person` value or an address from its message. `exit(withError:)` turns a `dictionary` call the parser refuses into `invalid_input` with exit 4 and the same fix, instead of the parser's usage exit 64. `--help` still prints the usage text with exit status 0. The other commands still reach the library's own error exit, so a refusal one of them throws exits 1 without an envelope.

Every command that reads the store declares a `GlobalOptions` option group and builds a `CLIContext` from it. `MetaBody` carries `schemaVersion`, `generatedAt`, `dbPath`, `warnings`, `nextCursor` and `hasMore`, so the paged commands such as `time-turner search` and `time-turner history` return their continuation token inside the envelope.

Every `speakers` command that writes takes `--dry-run`. A dry run reads the label or the batch and prints what the write would change without writing. A dry run of any of them, `assign`, `rename`, `clear`, `accept`, `reject`, `review run`, `review accept`, `review reject` or `review undo`, opens the store read-only and does not upgrade the schema. Against an older schema, where a table or a column is missing, it exits 6 with a fix that says so. A busy store or a file that is not a database exits 6 without that fix. The commands are meant to be run with `--dry-run` first and for real only on the operator's yes for that change.

`withMigration` calls `migrationWarnings` and returns the warnings for the envelope. When the store read then fails, the migration message becomes the error's `fix`. `CLIError` has an `exitCode` property that returns 4 for `invalidInput`, 3 for `notFound`, 5 for `databaseUnavailable`, 6 for `databaseError`, 7 for `configChanged` and 8 for `configOverwritten`.

---

## 4. DICTIONARY COMMANDS

The `dictionary` commands read and change `custom_words` in `config.json` of the support folder, with the Dictionary screen's search, filters, sort, import and export. Every other key of the file keeps its exact bytes.

```text
muesli-cli dictionary list [--query <text>] [--tag <tag> | --untagged] [--replacement with|plain] [--threshold strict|standard|loose] [--sort newest|oldest|az|za] [--limit <n>] [--support-dir <dir>]
muesli-cli dictionary show <word-or-id> [--support-dir <dir>]
muesli-cli dictionary add <word>... [--replacement <text>] [--threshold <70-95>] [--tag <tag>]... [--dry-run] [--support-dir <dir>]
muesli-cli dictionary edit <word-or-id>... [--replacement <text> | --clear-replacement] [--threshold <70-95>] [--add-tag <tag>]... [--remove-tag <tag>]... [--rename <text>] [--dry-run] [--support-dir <dir>]
muesli-cli dictionary remove <word-or-id>... [--dry-run] [--support-dir <dir>]
muesli-cli dictionary import <file> [--dry-run] [--support-dir <dir>]
muesli-cli dictionary export [--output <new-file>] [--dry-run] [--support-dir <dir>]
muesli-cli dictionary apply (--text <text> | --stdin | --meeting <id>) [--only-changed] [--db-path <path>] [--support-dir <dir>]
```

| Command | What it does |
|---|---|
| `list` | The words in the Dictionary screen's order with `shown`, `total`, `countLabel` and `tagCounts`. `--query` matches the text or the replacement, case and accents ignored. `--tag` is trimmed, its runs of spaces made one and matched with case ignored, and a blank `--tag` is refused. Read-only. |
| `show` | One word by its id, or by its text with case and runs of spaces ignored. Two stored words with that text are refused with both ids. On a stored dictionary that does not decode, a word the built-in default lacks is refused with `invalid_input`, as every write is, not reported as `not_found`. Read-only. |
| `add` | Adds words at 85 percent unless `--threshold` says otherwise. A word already present is refused with a fix that names `edit` and the word's id, or the word in single quotes when the list is the built-in default, whose id changes on every read. |
| `edit` | Changes words and keeps their ids and added dates. `--rename` takes one word, counted after the words are found, so a word named by its text and its id is one. `--remove-tag` matches a tag as `--add-tag` stores it, case and runs of spaces ignored, and a blank `--add-tag` or `--remove-tag` is refused. |
| `remove` | Removes words by id or text. |
| `import` | Merges a portable array or a Muesli `config.json` as the screen's import does, with `addedCount`, `updatedCount`, `skippedCount` and `adjustedThresholdCount` in `importSummary`. |
| `export` | The screen's portable JSON array, to a new file or in `data.words` without `--output`. The file is written to a temporary file in the target's folder and moved into place only when nothing is there, so it never overwrites a file, never leaves a partial one and never changes `config.json`. `--dry-run` refuses each output the real run refuses with the same message: a taken path or a link that points nowhere, a folder, a path ending in a slash, a missing, wrong or unwritable folder, a name over 255 bytes and a path of 1024 bytes or more. A stored dictionary that does not decode refuses `--output`, dry run or not. |
| `apply` | Runs the dictionary over a text or a stored transcript line by line, keeps timestamps and speaker labels, and lists each replacement with `line`, `heard`, `entry`, `entryID`, `written`, `similarity`, `kind` (`exact` or `fuzzy`) and `changesText`. `--text` and `--stdin` drop a leading byte order mark and read CRLF and CR as LF, standard input that is not UTF-8 is refused, and one line break at the end adds no line to `lineCount`. Saves nothing. |

### Writes

`add`, `edit`, `remove` and `import` each take `--dry-run`, which prints the change and writes nothing, not even a backup. A write prints `action`, `dryRun`, `changed`, `written`, `configPath`, `backupPath`, `retryBackupPath`, `muesliRunning`, `noticePosted`, `retried`, `verified`, `added`, `updated`, `removed`, `before`, `after`, `importSummary`, `dictionaryState` and `usesBuiltInDefault`. A change that changes nothing writes nothing, makes no backup and says "This changes no word, so nothing was written." in `meta.warnings`. After a confirmed write `dictionaryState` is `stored` and `usesBuiltInDefault` is `false`. An agent runs `--dry-run` first and the write only on the operator's yes for that change.

A write first makes a dated backup `config-backup-<yyyy-MM-dd-HHmmss>.json` beside `config.json` with mode 0600, with a `-2` or `-3` suffix within one second, and never overwrites one. It replaces `config.json` atomically with mode 0600 only when the file still holds the bytes it read, then posts `com.muesli.dictionaryChanged` for immediate delivery, so a menu-bar Muesli that is not the active app takes it in at once, and the running app's relay applies the words. The relay also reads the file once when the app starts, comparing the words without their ids, so a write during the app's launch is not lost. When Muesli runs, the command waits 1.5 seconds, reads the file again, writes once more on a miss or a file it cannot read back (`retried: true`) and fails with `config_overwritten` on a second miss. A retried `import` reports the counts of the second merge. With Muesli closed there is no wait.

Every failure after the first write landed keeps its own code and fix, and its message says the change was written once and names the first backup and its folder, then the step that failed. A failed second write also names the backup it made. A file that cannot be read back after the second write is reported as that, with both backups and the cause, never as a Muesli save. `config_overwritten` names both backups and the folder that holds them, which is the folder of the file `config.json` points to when it is a link.

A missing `custom_words` key shows Muesli's built-in default list, the one word `muesli`, and the first write stores it with the change and says so in `meta.warnings`. A stored value that does not decode shows the default too, and every write is refused until a backup is restored.

### Refusals and exit codes

The process exits with the code of the table, never 1, and `--help` exits 0.

| Code | Exit | When |
|---|---|---|
| `invalid_input` | 4 | A blank word or tag, a word already present (with a pointer to `edit`), a threshold outside 70 to 95 (refused, never clamped), `--rename` on more than one word or onto another word, no change flag, `--replacement` with `--clear-replacement`, an unreadable stored dictionary, a bad import file, standard input of `apply` that is not UTF-8, an export output that is taken, a folder or cannot be written, or a call the parser refuses, such as an unknown flag or a value of the wrong type. |
| `not_found` | 3 | An unknown word or id, a missing `config.json` or a missing import file. The fix of an unknown word names `muesli-cli dictionary list` to see every id and `--query` to find a word by its text. |
| `database_unavailable` | 5 | `apply --meeting` with no library at the database path. |
| `database_error` | 6 | `apply --meeting` on a file that is not a Muesli library, or a store read that fails. |
| `config_changed` | 7 | `config.json` changed between the read and the swap. Nothing is written and the backup is removed. Run the command again. |
| `config_overwritten` | 8 | A running Muesli saved over the change twice. The message names both backups and their folder. The fix is "Close Muesli, then run the command again." |

### Restoring a backup

Every write names its backup in `backupPath`. To undo a write, close Muesli, copy that `config-backup-*.json` over `config.json` in the same folder and keep mode 0600, then reopen Muesli, or run `muesli-cli dictionary list` to check. The backup is the whole file, so a setting changed after it goes back too.

```bash
cp "<support-dir>/config-backup-2026-12-09-101500.json" "<support-dir>/config.json"
```

---

## 5. IMPORTS AND TARGET

| Boundary | Rule |
|---|---|
| Imports | Every file imports `ArgumentParser`, `Foundation` and `MuesliCore`. `captures-command.swift`, `speakers-review-command.swift` and `transcribe-command.swift` also import `MuesliNativeApp`, `speakers-review-command.swift` adds `Dispatch`, and `time-turner-command.swift` adds `AVFoundation`, `ImageIO` and `UniformTypeIdentifiers`. `transcribe-command.swift` adds `AVFoundation`, `FluidAudio` and `WhisperKit`. |
| Target | The package manifest declares the `MuesliCLI` executable target for this folder, with `MuesliCore`, `MuesliNativeApp`, `ArgumentParser`, `FluidAudio` and `WhisperKit` as dependencies. |
| Runtime | The target passes a linker rpath of @executable_path/../Frameworks. |

---

## 6. ENTRYPOINTS

| Entrypoint | Command name | Purpose |
|---|---|---|
| `MuesliCLI` | `muesli-cli` | Root command. Writes the `spec` payload when it runs without a subcommand. |
| `SpecCommand` | `spec` | Prints every command with its usage and examples. |
| `InfoCommand` | `info` | Prints the resolved support directory, database path, app bundle path and executable path. |
| `ModelTermsCommand` | `model-terms` | Prints the MedASR agreement text and records `--accept`. |
| `TranscribeCommand` | `transcribe` | Transcribes a local audio file. |
| `MeetingsCommand` | `meetings` | Holds `list`, `get`, `search` and `update-notes`. |
| `SpeakersCommand` | `speakers` | Holds `people`, `show`, `assign`, `rename`, `clear`, `accept`, `reject` and `review`. |
| `SpeakersReviewCommand` | `speakers review` | Holds `run`, `list`, `show`, `accept`, `reject` and `undo`. |
| `DictionaryCommand` | `dictionary` | Holds `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`. |
| `DictationsCommand` | `dictations` | Holds `list` and `get`. |
| `TimeTurnerCommand` | `time-turner` | Holds `history`, `search` and `get`. |
| `HistoryCommand` | `history` | Holds `sample` and `read`. |
| `SkillsCommand` | `skills` | Holds `list` and `get`. |
| `CapturesCommand` | `captures` | Holds `list`, `get`, `frames` and `zoom`. |

---

## 7. VALIDATION

```bash
bash scripts/fork.sh build
```

The last output line starts with `ok`. Run it from the root of the repository. Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 8. RELATED

- [README of the folder above](../../README.md)
- [App architecture document](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
