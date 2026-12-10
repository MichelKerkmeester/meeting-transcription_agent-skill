---
title: "Reject a speaker review batch"
description: "The speakers review reject command rejects every suggestion of one review batch that nobody decided yet, so the matcher stops proposing those people on those labels."
trigger_phrases:
  - "reject a speaker review batch"
  - "muesli-cli speakers review reject"
  - "reject all speaker suggestions"
  - "discard a speaker review"
version: 1.0.0.0
---

# Reject a speaker review batch (muesli-cli speakers review reject)

## 1. OVERVIEW

The speakers review reject command rejects every suggestion of one review batch that nobody decided yet, so the matcher stops proposing those people on those labels.

An agent uses it when the operator says no to a whole batch. One label at a time takes `speakers reject` instead, and taking the whole batch back takes `speakers review undo`.

---

## 2. HOW IT WORKS

`muesli-cli speakers review reject <batch>` takes a batch id from `speakers review list` and may take `--dry-run`. An unknown id fails with `not_found`. `SpeakerCLI.reviewDecide` reads the rows of the batch and takes each one in state `suggested`. For each it calls `SpeakerAssignmentService.reject`, which records a rejection with its time on that label and removes the suggestion. The reject checks inside its own transaction that the suggestion is still there, so a suggestion that the app accepted or rejected after the batch was read is kept as it is, not counted, and named with the result `skipped: the suggestion changed`. Just before each decision the command reads the name the label holds, with its source and lock, and carries it into the write, so a label that another writer named in between, or whose voice name of the same person was confirmed by hand in between, is left alone and named with the result `skipped: the label was named meanwhile`.

The `SpeakerReviewDecisionPayload` carries `action`, `batchID`, `dryRun`, `changed`, `items`, `undo` and `undoNote`. Each item carries `meetingID`, `label`, `personID`, `name` and `result`, which reads `rejected`, `would reject` in a dry run or one of the skip results. `changed` counts the rejected items, and in a dry run the items it would take. `undo` is `muesli-cli speakers review undo <batch>`, followed by the `--db-path` and `--support-dir` the call was given. That undo removes the rejections made on the labels of the batch since it began, and also the rest of the batch, including any names accepted from it. `undo` and `undoNote` always print, as `null` when they hold nothing. `undo` is printed only when the reject changed something. A dry run has `undo` `null` and the `undoNote` "A dry run writes nothing, so there is nothing to undo.", and a run that changed nothing has `undo` `null` and "Nothing changed, so there is nothing to undo."

Each rejection is its own store transaction, and the command posts `com.muesli.speakerNamesChanged` once when it changed anything, also when a later row fails and ends the command. A store failure after at least one rejection fails with `database_error`, "<n> suggestion(s) was/were rejected before a store failure stopped the rest: ...", and a fix that names `muesli-cli speakers review show <batch>` and `muesli-cli speakers review undo <batch>`, each with the same `--db-path` and `--support-dir`. Any other store failure exits 6 with `database_error`, and when the schema upgrade at the start failed, that failure is its fix. With `--dry-run` the command opens the database read-only, does not upgrade the schema and writes and posts nothing. Against a database without the speaker tables or columns a dry run fails with `database_error` and the fix that says a dry run does not upgrade the schema. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, and its `command` reads `muesli-cli speakers review reject`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 796: SpeakersReviewRejectCommand declares the command, its batch argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 569: reviewDecide rejects each undecided suggestion of the batch and reports each result |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 94: reject records one rejection |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 703: rejectSpeaker records the rejection with its time and removes the suggestion in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks that rejecting a review records a rejection, so the person is not proposed again |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-reject.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-show.md](speakers-review-show.md) - Shows the suggestions before a decision
- [speakers-review-undo.md](speakers-review-undo.md) - Undoes the batch with its rejections
- [speakers-reject.md](speakers-reject.md) - Rejects the suggestion of one label
