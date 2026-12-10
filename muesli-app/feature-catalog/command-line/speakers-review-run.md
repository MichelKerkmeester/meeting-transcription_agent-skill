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

`muesli-cli speakers review run` takes `--limit`, `--allow-download` and `--dry-run`. A `--limit` under 1 fails with `invalid_input`. The command reads the speaker keys of the config file, and when voice memory is off it fails with `invalid_input` and "Voice memory is off, so a review has nothing to match against." `SpeakerBackfillService.candidates` offers each completed meeting with a saved recording path, a transcript and no stored voice print, newest first, and `--limit N` keeps the newest N. `audioSeconds` sums the stored durations of the kept meetings.

`--dry-run` stops there: it prints the counts, says in `notes` when the speaker model is not on this Mac, loads no model, reads no audio and writes nothing. A real run needs the speaker model in the local cache, which `NativeRecordingDiarizer.modelsAreCached` checks. Without it the command fails with `not_found` and the fix "Open Muesli once so it downloads the speaker model, or pass --allow-download to let this command download it. The download carries no meeting content." Only `--allow-download` lets the command download the model.

The run takes a new batch id and passes the service one diarizer from `NativeRecordingDiarizer.makeDiarize`, which loads the model on the first recording and keeps it for the run. The service matches with automatic naming off, so every row it stores is `suggested`. stdout holds one JSON envelope, and stderr holds one line per meeting, `speakers review: meeting <n> of <total> (id <id>)`. A failure while a meeting is read fails with `database_error` and "The review stopped and its rows were removed: ...".

Ctrl-C cancels the run task through `runUntilInterrupted`. When the service sees the cancel, it removes every row of the batch, and the envelope carries `cancelled: true`, `interrupted: true` and no batch id. An interrupt that comes after the service finished keeps the rows and the batch. Either way the command exits 130 after it printed the envelope.

The `SpeakerReviewRunPayload` carries `dryRun`, `batchID`, `speakerModelCached`, `candidateCount`, `selectedCount`, `audioSeconds`, `limit`, `reviewedMeetings`, `skippedMeetings`, `suggestions`, `cancelled`, `interrupted`, `notes` and `undo`. A suggestion row carries `meetingID`, `meetingTitle`, `label`, `route`, `state`, `personID`, `name`, `identifierOnly`, `score` and `confidence`. `undo` is `muesli-cli speakers review undo <batch>`. After a run that stored a batch the command posts `com.muesli.speakerNamesChanged` for the running app.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 458: SpeakersReviewRunCommand declares the limit, download and dry run options, emits the envelope and exits 130 after an interrupt |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 161: reviewRun checks voice memory and the model, counts the candidates and the audio, runs the batch and builds the payload |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 139: runUntilInterrupted runs the review as a task that a SIGINT cancels |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 25: SpeakerReviewRunPayload shapes the printed result |
| `native/muesli-native/sources/muesli-core/speaker-backfill-service.swift` | Shared | line 124: candidates lists the completed meetings with a recording, a transcript and no stored print |
| `native/muesli-native/sources/muesli-core/speaker-backfill-service.swift` | Shared | line 203: run diarizes each recording, stores suggestions under the batch and removes them on a cancel |
| `native/muesli-native/sources/muesli-native-app/native-recording-diarizer.swift` | Shared | line 19: NativeRecordingDiarizer exposes the model cache check and one diarizer per run |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks a suggestion from a stored voice with no name applied and one progress line per meeting, a dry run that never diarizes or writes, the limit, the missing model, voice memory off and an interrupt that removes every row of the run |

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
