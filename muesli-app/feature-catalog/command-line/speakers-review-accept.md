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

`muesli-cli speakers review accept <batch>` takes a batch id from `speakers review list` and may take `--dry-run`. An unknown id fails with `not_found`. `SpeakerCLI.reviewDecide` reads the rows of the batch and takes each one in state `suggested`. For each it calls `SpeakerAssignmentService.accept` with the meeting, the route, the label and the person, so the label holds a locked user name that keeps the batch id and its print teaches. A suggestion that changed since the read is skipped and named with the result `skipped: the suggestion changed`.

The `SpeakerReviewDecisionPayload` carries `action`, `batchID`, `dryRun`, `changed`, `items` and `undo`. Each item carries `meetingID`, `label`, `personID`, `name` and `result`, which reads `accepted`, `would accept` in a dry run or the skip result. `changed` counts the accepted items, and in a dry run the items it would take. `undo` is `muesli-cli speakers review undo <batch>`, which removes the whole batch with the names it applied, and it is left out when the batch had nothing waiting. Each accept is its own store transaction, and the command posts `com.muesli.speakerNamesChanged` once when it changed anything. With `--dry-run` it writes and posts nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 513: SpeakersReviewAcceptCommand declares the command, its batch argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 360: reviewDecide accepts each undecided suggestion of the batch and reports each result |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 55: accept confirms one suggested person and keeps its batch |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1828: speakerBatchAssignments reads the rows of the batch |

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
