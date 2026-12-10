---
title: "Show a speaker review batch"
description: "The speakers review show command lists the name rows of one review batch with the meeting, the label, the person, the state and how sure each suggestion is."
trigger_phrases:
  - "show a speaker review batch"
  - "muesli-cli speakers review show"
  - "suggestions of a review"
  - "what did the speaker review find"
version: 1.0.0.0
---

# Show a speaker review batch (muesli-cli speakers review show)

## 1. OVERVIEW

The speakers review show command lists the name rows of one review batch with the meeting, the label, the person, the state and how sure each suggestion is.

An agent reads it before it accepts or rejects a batch, so the operator sees every proposed name first. The command is read-only.

---

## 2. HOW IT WORKS

`muesli-cli speakers review show <batch>` takes a batch id from `speakers review list`. An unknown id fails with `not_found`, "No review batch has the id ...", and a fix that names `speakers review list`. Only a batch that `speakers review list` shows is found, so an id without the `review-` prefix, such as that of an audio import or of a review run in the app, fails the same way. The fix does not carry `--db-path` or `--support-dir`, so add them when the call used them. A failure of the store read exits 6 with `database_error`, and when the schema upgrade at the start failed, that failure is its fix. Every refusal prints the JSON failure envelope with its exit status, 3 for `not_found`, and its `command` reads `muesli-cli speakers review show`. A call without a batch id exits 4 with `invalid_input` and the fix "Run `muesli-cli spec` for valid usage.". The command reads the speaker keys of the config file for the confidence floors.

`speakerBatchAssignments` returns every name row that carries the batch id: the suggestions still waiting with `state` `suggested` and the accepted ones with `state` `applied`. A rejected suggestion is gone from the store and does not show. Each `SpeakerReviewSuggestionRow` carries `meetingID`, `meetingTitle`, `label`, `route`, `state`, `personID`, `name`, `identifierOnly`, `score` and `confidence`, which reads `high`, `medium` or `low` by the same two floors as `speakers show`. `SpeakerReviewShowPayload` adds `batchID`, `startedAt` and `meetingIDs`. A name that is only an address or a number is left out, and `identifierOnly` reads `true`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Handler | line 764: SpeakersReviewShowCommand declares the command and its batch argument and emits the payload |
| `native/muesli-native/sources/muesli-cli/speakers-review-command.swift` | Shared | line 555: reviewShow finds the batch and builds its rows with their confidence |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1968: speakerBatchAssignments reads the name rows of one batch |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-roster-tests.swift` | Automated test | `SpeakerReviewStoreReadTests` checks that a batch lists its rows with their state |
| `native/muesli-native/tests/muesli-tests/speaker-cli-review-tests.swift` | Automated test | `SpeakerCLIReviewTests` checks that list and show read a review back from the store |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-review-show.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-review-list.md](speakers-review-list.md) - Lists the batch ids
- [speakers-review-accept.md](speakers-review-accept.md) - Accepts the waiting suggestions of a batch
- [speakers-review-reject.md](speakers-review-reject.md) - Rejects the waiting suggestions of a batch
