---
title: "List speaker review batches"
description: "The speakers review list command lists the review batches of the library, newest first, with their start time, meetings and counts."
trigger_phrases:
  - "list speaker review batches"
  - "muesli-cli speakers review list"
  - "find a review batch id"
  - "older meetings reviews"
version: 1.0.0.0
---

# List speaker review batches (muesli-cli speakers review list)

## 1. OVERVIEW

The speakers review list command lists the review batches of the library, newest first, with their start time, meetings and counts.

An agent reads it to find the batch id that `speakers review show`, `accept`, `reject` and `undo` take. The app keeps its own review report in memory only, so this list reads each batch back from the store. The command is read-only.

---

## 2. HOW IT WORKS

`muesli-cli speakers review list` takes no argument besides the global `--db-path` and `--support-dir`. `SpeakerCLI.reviewList` calls `speakerReviewBatches`, which groups the stored voice prints by batch id and keeps a batch only when its id starts with `review-` and every one of its prints is on the `mixed` route. That is what a review of a kept recording from the command line stores. An audio import also stores mixed prints under a batch id, without that prefix, so it is not mistaken for a review. A capture at the end of a live meeting stores system or microphone prints, so it never appears here either. Its cost: the older meetings review of the People page in the Muesli app still takes a plain batch id, so this list does not show a review run in the app. A failure of the store read exits 6 with `database_error`, and when the schema upgrade at the start failed, that failure is its fix. A refusal prints the JSON failure envelope, such as exit status 5 with `database_unavailable` when no database is at the path, and its `command` reads `muesli-cli speakers review list`.

Each `SpeakerReviewBatchRow` carries `batchID`, `startedAt`, `meetingIDs`, `voicePrints`, `suggested` and `applied`. `startedAt` is the time of the first print of the batch as an ISO 8601 string. `suggested` and `applied` count the name rows that still carry the batch id: an accepted suggestion keeps it and counts as applied, and a rejected one is gone.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 751: SpeakersReviewListCommand declares the command and emits the rows |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 513: reviewList maps each stored batch to a `SpeakerReviewBatchRow` |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1921: speakerReviewBatches reads the batches of mixed route prints with their meetings and counts |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-roster-tests.swift` | Automated test | `SpeakerReviewStoreReadTests` checks that only mixed route prints form a batch, with its counts and start |
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks that list and show read a review back from the store |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-list.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-run.md](speakers-review-run.md) - Makes a review batch
- [speakers-review-show.md](speakers-review-show.md) - Shows the suggestions of one batch
