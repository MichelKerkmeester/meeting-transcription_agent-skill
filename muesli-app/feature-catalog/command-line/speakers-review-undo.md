---
title: "Undo a speaker review batch"
description: "The speakers review undo command removes one review batch: its voice prints, the names it suggested or applied and the rejections made on its labels since it began."
trigger_phrases:
  - "undo a speaker review batch"
  - "muesli-cli speakers review undo"
  - "take back a speaker review"
  - "undo this review"
version: 1.0.0.0
---

# Undo a speaker review batch (muesli-cli speakers review undo)

## 1. OVERVIEW

The speakers review undo command removes one review batch: its voice prints, the names it suggested or applied and the rejections made on its labels since it began.

It does what **Undo this review** does on the review sheet of the app, from a batch id read back from the store. This undo has no undo of its own.

---

## 2. HOW IT WORKS

`muesli-cli speakers review undo <batch>` takes a batch id from `speakers review list` and may take `--dry-run`. An unknown id fails with `not_found`, and so does an id that `speakers review list` does not show, such as that of an audio import or of a review run in the app, whose ids lack the `review-` prefix. `SpeakerCLI.reviewUndo` collects, for each meeting of the batch, the labels that hold a print of the batch, and the rejection records on those labels made at or after the batch's first print time.

A rejection row carries no batch id, so that time rule stands in for the list the app keeps in memory. Its cost: a rejection the operator made later, in the app or with `speakers reject`, on one of those labels is removed too. That only lets the matcher propose that person on that label again, and no name is written.

`deleteSpeakerRows` then removes, in one transaction, the prints of the batch, every name row that carries its batch id, which includes the names accepted from it, and the collected rejections. The meetings of the batch then hold no print of it and are offered to the next review again. The command posts `com.muesli.speakerNamesChanged` for the running app. The `SpeakerReviewUndoPayload` carries `batchID`, `dryRun`, `removedVoicePrints`, `removedAssignments` and `removedRejections`, each with `meetingID`, `label`, `personID` and `name`. A `name` that is only an address or a number is left out. With `--dry-run` it opens the database read-only, does not upgrade the schema, prints what it would remove and writes and posts nothing. Against a database without the speaker tables or columns a dry run fails with `database_error` and the fix that says a dry run does not upgrade the schema. A store failure exits 6 with `database_error`, and when the schema upgrade at the start failed, that failure is its fix. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, and its `command` reads `muesli-cli speakers review undo`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 814: SpeakersReviewUndoCommand declares the command, its batch argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 666: reviewUndo collects the batch's labels and the rejections the time rule covers and removes them |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1984: speakerRejectionRecords reads the rejections of a meeting with the time each was made |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1197: deleteSpeakerRows removes the batch rows and the given rejections in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks that undo removes the batch, the names it applied and the rejections made since it began, and keeps older rejections |
| `native/muesli-native/tests/muesli-tests/speaker-roster-tests.swift` | Automated test | `SpeakerReviewStoreReadTests` checks that rejection records carry the time they were made |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-undo.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-run.md](speakers-review-run.md) - Makes a review batch
- [speakers-review-list.md](speakers-review-list.md) - Lists the batch ids
- [older-meeting-speaker-review.md](../meetings-library/older-meeting-speaker-review.md) - The undo on the review sheet of the app
