---
title: "Run the older meetings speaker review"
description: "The speakers review run command listens again to the kept recordings of older meetings and stores name suggestions from stored voices as one review batch. It names nothing."
trigger_phrases:
  - "run the older meetings speaker review"
  - "muesli-cli speakers review run"
  - "suggest speakers for past meetings"
  - "review older meetings from the command line"
version: 1.0.0.0
---

# Run the older meetings speaker review (muesli-cli speakers review run)

## 1. OVERVIEW

The speakers review run command listens again to the kept recordings of older meetings and stores name suggestions from stored voices as one review batch. It names nothing.

It is the command line form of **Review older meetings** on the People page. Every row it writes is a suggestion that `speakers review accept`, `reject` or `undo` decides later, by its batch id.

---

## 2. HOW IT WORKS

`muesli-cli speakers review run` takes `--limit`, `--allow-download` and `--dry-run`. A `--limit` under 1 fails with `invalid_input`, exit status 4 and "--limit must be 1 or more." before the database is looked at, so a missing database cannot hide a wrong call. The command reads the speaker keys of the config file, and when voice memory is off it fails with `invalid_input` and "Voice memory is off, so a review has nothing to match against." `SpeakerBackfillService.candidates` offers each completed meeting with a saved recording path, a transcript and no stored voice print, newest first, and `--limit N` keeps the newest N. `audioSeconds` sums the stored durations of only the kept meetings a real run would listen to. `SpeakerBackfillService.readable`, the check the run itself makes before it reads a meeting, leaves out a meeting whose recording is no longer on disk, whose meeting row is gone, whose start time cannot be read or whose transcript has no timed `[HH:mm:ss]` speaker line, so a dry run never counts audio the run would skip.

`--dry-run` stops there: it prints the counts, says in `notes` when the speaker model is not on this Mac, loads no model, reads no audio and writes nothing. A dry run opens the database read-only and does not upgrade the schema, so against a database without the speaker tables or columns it fails with `database_error` and the fix "A dry run does not upgrade the schema. Run the command once without --dry-run, or open Muesli, then try again." A real run needs the speaker model in the local cache, which `NativeRecordingDiarizer.modelsAreCached` checks. Without it the command fails with `not_found` and the fix "Open Muesli once so it downloads the speaker model, or pass --allow-download to let this command download it. The download carries no meeting content." Only `--allow-download` lets the command download the model.

The run takes a new batch id from `SpeakerBackfillService.newReviewBatchID`, which starts with `review-` so the review commands can tell a review from an audio import, and passes the service one diarizer from `NativeRecordingDiarizer.makeDiarize`, which loads the model on the first recording and keeps it for the run. The service matches with automatic naming off, so every row it stores is `suggested`. stdout holds one JSON envelope, and stderr holds one line per meeting, `speakers review: meeting <n> of <total> (id <id>)`. A store failure while the meetings are read stops the run with `database_error`, exit status 6. The service removes the rows of the batch before it gives up. The command then posts `com.muesli.speakerNamesChanged`, so the running app reads again, whether the rows remain or were removed, because an app window may have read rows stored before the failure. It then reads the store again rather than assume the rows went. When no row is left, the message reads "The review stopped on a store failure and left no row behind: ..." with no fix. When rows remain, or the store cannot tell, it reads "The review stopped on a store failure and its rows could not be removed: ..." with the fix "Run `muesli-cli speakers review undo <batch>`." followed by the `--db-path` and `--support-dir` the call was given.

The command starts watching for Ctrl-C before it opens the database, and from then on SIGINT stays ignored until the process exits, so a Ctrl-C never kills it halfway. A Ctrl-C that arrives before the review starts its work cancels the run before anything is written, with the note "The review was cancelled before it wrote anything." Ctrl-C during the review cancels the run task through `runUntilInterrupted`. When the service sees the cancel, it removes every row of the batch. An interrupt that lands after the service's last check is settled the same way by `settleInterruptedRun`, which removes the rows the run wrote. In each case the envelope carries `cancelled: true`, `interrupted: true` and `batchID` `null`, and the command exits 130 after it printed the envelope, so exit 130 always means nothing was kept. A run cancelled after its work began, with the note "The review was cancelled and every row it wrote was removed.", posts `com.muesli.speakerNamesChanged` once the rows are gone, so an app window that showed a suggestion from the run reads again and stops showing it. A run cancelled before its work began posts nothing. When those rows cannot be removed, the command fails with `database_error` and a fix that names `speakers review undo <batch>` with the same `--db-path` and `--support-dir`, and it posts no notice. Once the review itself has finished, a Ctrl-C changes nothing, so the command prints the envelope with the batch and exits 0. A dry run ignores Ctrl-C too, and it writes nothing either way.

When the run stored its suggestions but a later read fails, the command still tells the running app, and fails with `database_error`, "The review stored its suggestions but could not read them back: ...", and a fix that names `muesli-cli speakers review show <batch>` to see them and `muesli-cli speakers review undo <batch>` to remove them, each with the same `--db-path` and `--support-dir`. Any other store failure exits 6 with `database_error`. When the schema upgrade at the start failed, that failure is the fix of such an error, as it is for the other review commands.

The `SpeakerReviewRunPayload` carries `dryRun`, `batchID`, `speakerModelCached`, `candidateCount`, `selectedCount`, `audioSeconds`, `limit`, `reviewedMeetings`, `skippedMeetings`, `suggestions`, `cancelled`, `interrupted`, `notes`, `undo` and `undoNote`. A suggestion row carries `meetingID`, `meetingTitle`, `label`, `route`, `state`, `personID`, `name`, `identifierOnly`, `score` and `confidence`. `undo` is `muesli-cli speakers review undo <batch>`, followed by the `--db-path` and `--support-dir` the call was given, so it reaches the same database. `batchID`, `undo` and `undoNote` always print, as `null` when they hold nothing. A run that stored no row, such as a dry run, a run with no meeting waiting, a cancelled run or a run that could read none of its meetings, has `batchID` and `undo` `null`, since there is nothing to undo. `undoNote` then reads "A dry run writes nothing, so there is nothing to undo." for a dry run and "The review kept no row, so there is nothing to undo." otherwise. A run that ends normally posts `com.muesli.speakerNamesChanged` for the running app only when it stored its batch. A run cancelled after its work began and a run stopped by a store failure post it too, as described above. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, and its `command` reads `muesli-cli speakers review run`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 713: SpeakersReviewRunCommand declares the limit, download and dry run options, emits the envelope and exits 130 after an interrupt |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 252: reviewRun checks voice memory and the model, counts the candidates and the audio, runs the batch and builds the payload |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 225: runUntilInterrupted runs the review as a task that a SIGINT cancels |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 25: SpeakerReviewRunPayload shapes the printed result |
| `native/muesli-native/sources/muesli-core/speaker-backfill-service.swift` | Shared | line 133: candidates lists the completed meetings with a recording, a transcript and no stored print |
| `native/muesli-native/sources/muesli-core/speaker-backfill-service.swift` | Shared | line 230: run diarizes each recording, stores suggestions under the batch and removes them on a cancel |
| `native/muesli-native/sources/muesli-core/speaker-backfill-service.swift` | Shared | line 213: readable is the one check of whether the run would read a meeting, which the run and the dry run audio count share |
| `native/muesli-native/sources/muesli-native-app/native-recording-diarizer.swift` | Shared | line 19: NativeRecordingDiarizer exposes the model cache check and one diarizer per run |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks a suggestion from a stored voice with no name applied and one progress line per meeting, a dry run that never diarizes or writes, the limit, the missing model, voice memory off and an interrupt that removes every row of the run, and "a dry run counts only the audio a real run reads, leaving out a kept recording whose transcript has no timed line or whose start cannot be read" |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-run.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-list.md](speakers-review-list.md) - Lists the review batches
- [speakers-review-undo.md](speakers-review-undo.md) - Undoes a review batch
- [older-meeting-speaker-review.md](../meetings-library/older-meeting-speaker-review.md) - The same review on the People page
