---
title: "Accept a speaker review batch"
description: "The speakers review accept command accepts every suggestion of one review batch that nobody decided yet, one by one, as Accept all on the review sheet of the app does."
trigger_phrases:
  - "accept a speaker review batch"
  - "muesli-cli speakers review accept"
  - "accept all speaker suggestions"
  - "apply a speaker review"
version: 1.0.0.0
---

# Accept a speaker review batch (muesli-cli speakers review accept)

## 1. OVERVIEW

The speakers review accept command accepts every suggestion of one review batch that nobody decided yet, one by one, as **Accept all** on the review sheet of the app does.

An agent uses it after the operator read `speakers review show` and said yes to the whole batch. One label at a time takes `speakers accept` instead.

---

## 2. HOW IT WORKS

`muesli-cli speakers review accept <batch>` takes a batch id from `speakers review list` and may take `--dry-run`. An unknown id fails with `not_found`. `SpeakerCLI.reviewDecide` reads the rows of the batch and takes each one in state `suggested`. For each it calls `SpeakerAssignmentService.accept` with the meeting, the route, the label and the person, so the label holds a locked user name that keeps the batch id and its print teaches. The accept checks inside its own transaction that the suggestion is still there, so a suggestion that was rejected or otherwise changed after the batch was read is kept as it is and named with the result `skipped: the suggestion changed`. Just before each decision the command reads the name the label holds, with its source and lock, and carries it into the write, so a label that another writer named in between, or whose voice name of the same person was confirmed by hand in between, is left alone and named with the result `skipped: the label was named meanwhile`. When the person already holds the label, nothing is written and the item reads `skipped: already named`.

The `SpeakerReviewDecisionPayload` carries `action`, `batchID`, `dryRun`, `changed`, `items`, `undo` and `undoNote`. Each item carries `meetingID`, `label`, `personID`, `name` and `result`, which reads `accepted`, `would accept` in a dry run or one of the skip results. `changed` counts the accepted items, and in a dry run the items it would take. A skipped item is not counted. `undo` is `muesli-cli speakers review undo <batch>`, followed by the `--db-path` and `--support-dir` the call was given, which removes the whole batch with the names it applied rather than bringing the suggestions back. `undo` and `undoNote` always print, as `null` when they hold nothing. `undo` is printed only when the accept changed something. A dry run has `undo` `null` and the `undoNote` "A dry run writes nothing, so there is nothing to undo.", and a run that changed nothing, such as one where every item was skipped, has `undo` `null` and "Nothing changed, so there is nothing to undo."

Each accept is its own store transaction, and the command posts `com.muesli.speakerNamesChanged` once when it changed anything, also when a later row fails and ends the command. A store failure after at least one accept fails with `database_error`, "<n> suggestion(s) was/were accepted before a store failure stopped the rest: ...", and a fix that names `muesli-cli speakers review show <batch>` to see what is left and `muesli-cli speakers review undo <batch>` to remove the whole review, each with the same `--db-path` and `--support-dir`. Any other store failure exits 6 with `database_error`, and when the schema upgrade at the start failed, that failure is its fix. With `--dry-run` the command opens the database read-only, does not upgrade the schema and writes and posts nothing. Against a database without the speaker tables or columns a dry run fails with `database_error` and the fix "A dry run does not upgrade the schema. Run the command once without --dry-run, or open Muesli, then try again." A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, and its `command` reads `muesli-cli speakers review accept`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 778: SpeakersReviewAcceptCommand declares the command, its batch argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 569: reviewDecide accepts each undecided suggestion of the batch and reports each result |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 59: accept confirms one suggested person and keeps its batch |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1968: speakerBatchAssignments reads the rows of the batch |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks that accepting a review applies each suggestion, that a dry run changes nothing and that the batch id stays on the accepted rows |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-accept.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-show.md](speakers-review-show.md) - Shows the suggestions before a decision
- [speakers-review-undo.md](speakers-review-undo.md) - Undoes the batch with its accepted names
- [speakers-accept.md](speakers-accept.md) - Accepts the suggestion of one label
