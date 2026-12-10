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

`withMigration` calls `migrationWarnings` and returns the warnings for the envelope. When the store read then fails, the migration message becomes the error's `fix`. `CLIError` has an `exitCode` property that returns 4 for `invalidInput`, 3 for `notFound`, 5 for `databaseUnavailable` and 6 for `databaseError`.

---

## 4. IMPORTS AND TARGET

| Boundary | Rule |
|---|---|
| Imports | Every file imports `ArgumentParser`, `Foundation` and `MuesliCore`. `captures-command.swift`, `speakers-review-command.swift` and `transcribe-command.swift` also import `MuesliNativeApp`, `speakers-review-command.swift` adds `Dispatch`, and `time-turner-command.swift` adds `AVFoundation`, `ImageIO` and `UniformTypeIdentifiers`. `transcribe-command.swift` adds `AVFoundation`, `FluidAudio` and `WhisperKit`. |
| Target | The package manifest declares the `MuesliCLI` executable target for this folder, with `MuesliCore`, `MuesliNativeApp`, `ArgumentParser`, `FluidAudio` and `WhisperKit` as dependencies. |
| Runtime | The target passes a linker rpath of @executable_path/../Frameworks. |

---

## 5. ENTRYPOINTS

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
| `DictationsCommand` | `dictations` | Holds `list` and `get`. |
| `TimeTurnerCommand` | `time-turner` | Holds `history`, `search` and `get`. |
| `HistoryCommand` | `history` | Holds `sample` and `read`. |
| `SkillsCommand` | `skills` | Holds `list` and `get`. |
| `CapturesCommand` | `captures` | Holds `list`, `get`, `frames` and `zoom`. |

---

## 6. VALIDATION

```bash
bash scripts/fork.sh build
```

The last output line starts with `ok`. Run it from the root of the repository. Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 7. RELATED

- [README of the folder above](../../README.md)
- [App architecture document](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
