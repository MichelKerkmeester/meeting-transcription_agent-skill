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
| `speakers-command.swift` | Defines `SpeakersCommand` with its `people`, `show`, `assign`, `rename`, `clear`, `accept` and `reject` subcommands, the payloads `SpeakerShowPayload` and `SpeakerWritePayload`, and `SpeakerCLI`, which reads the people through the store's `searchMeetingPeople`, reads the labels of a meeting through `SpeakerRoster` and writes through `SpeakerAssignmentService`. A write prints `before`, `after` and an `undo` command, and posts the cross-process speaker names notice. |
| `speakers-review-command.swift` | Defines `SpeakersReviewCommand` with its `run`, `list`, `show`, `accept`, `reject` and `undo` subcommands. `run` drives `SpeakerBackfillService` over the kept recordings of older meetings, prints progress on stderr and removes every row it wrote when Ctrl-C lands during the review. `SpeakerReviewEnvironment` lets a test stand in a fake speaker model. |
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

The `MuesliCLI` configuration lists the top-level subcommands, and `specPayload()` supplies the usage strings and examples behind the `spec` command. `main()` sets `MLX_ENABLE_TF32` to 0 and parses the `captures` verb itself, so a parser error keeps the same command name and resolved paths as a runtime error. `failureContext` builds that command name and context from the `list`, `get`, `frames` and `zoom` arguments.

Every command that reads the store declares a `GlobalOptions` option group and builds a `CLIContext` from it. `MetaBody` carries `schemaVersion`, `generatedAt`, `dbPath`, `warnings`, `nextCursor` and `hasMore`, so the paged commands such as `time-turner search` and `time-turner history` return their continuation token inside the envelope.

Every `speakers` command that writes takes `--dry-run`. A dry run reads the label or the batch and prints what the write would change without writing. The commands are meant to be run with `--dry-run` first and for real only on the operator's yes for that change.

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
| `list` | The words in the Dictionary screen's order with `shown`, `total`, `countLabel` and `tagCounts`. `--query` matches the text or the replacement, case and accents ignored. Read-only. |
| `show` | One word by its id, or by its text with case and runs of spaces ignored. Two stored words with that text are refused with both ids. Read-only. |
| `add` | Adds words at 85 percent unless `--threshold` says otherwise. |
| `edit` | Changes words and keeps their ids and added dates. `--rename` takes one word. |
| `remove` | Removes words by id or text. |
| `import` | Merges a portable array or a Muesli `config.json` as the screen's import does, with `addedCount`, `updatedCount`, `skippedCount` and `adjustedThresholdCount` in `importSummary`. |
| `export` | The screen's portable JSON array, to a new file or in `data.words` without `--output`. Never overwrites a file and never changes `config.json`. |
| `apply` | Runs the dictionary over a text or a stored transcript line by line, keeps timestamps and speaker labels, and lists each replacement with `line`, `heard`, `entry`, `entryID`, `written`, `similarity`, `kind` (`exact` or `fuzzy`) and `changesText`. Saves nothing. |

### Writes

`add`, `edit`, `remove` and `import` each take `--dry-run`, which prints the change and writes nothing, not even a backup. A write prints `action`, `dryRun`, `changed`, `written`, `configPath`, `backupPath`, `retryBackupPath`, `muesliRunning`, `noticePosted`, `retried`, `verified`, `added`, `updated`, `removed`, `before`, `after`, `importSummary`, `dictionaryState` and `usesBuiltInDefault`. A change that changes nothing writes nothing and says so in `meta.warnings`. An agent runs `--dry-run` first and the write only on the operator's yes for that change.

A write first makes a dated backup `config-backup-<yyyy-MM-dd-HHmmss>.json` beside `config.json` with mode 0600, with a `-2` or `-3` suffix within one second, and never overwrites one. It replaces `config.json` atomically with mode 0600 only when the file still holds the bytes it read, then posts `com.muesli.dictionaryChanged`, which the running app's relay takes in. When Muesli runs, the command waits 1.5 seconds, reads the file again, writes once more on a miss (`retried: true`) and fails with `config_overwritten` on a second miss. With Muesli closed there is no wait.

A missing `custom_words` key shows Muesli's built-in default list, the one word `muesli`, and the first write stores it with the change. A stored value that does not decode shows the default too, and every write is refused until a backup is restored.

### Refusals and exit codes

| Code | Exit | When |
|---|---|---|
| `invalid_input` | 4 | A blank word, a word already present (with a pointer to `edit`), a threshold outside 70 to 95 (refused, never clamped), `--rename` on more than one word or onto another word, no change flag, `--replacement` with `--clear-replacement`, an unreadable stored dictionary, a bad import file or an existing export file. |
| `not_found` | 3 | An unknown word or id, a missing `config.json` or a missing import file. |
| `config_changed` | 7 | `config.json` changed between the read and the swap. Nothing is written and the backup is removed. Run the command again. |
| `config_overwritten` | 8 | A running Muesli saved over the change twice. The message names the backup. The fix is "Close Muesli, then run the command again." |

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
