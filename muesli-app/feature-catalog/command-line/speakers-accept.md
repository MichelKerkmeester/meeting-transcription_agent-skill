---
title: "Accept a speaker suggestion"
description: "The speakers accept command turns the name suggestion on one speaker label into a locked user name and keeps the review batch of that suggestion."
trigger_phrases:
  - "accept a speaker suggestion"
  - "muesli-cli speakers accept"
  - "confirm a suggested speaker name"
  - "use this name from the command line"
version: 1.0.0.0
---

# Accept a speaker suggestion (muesli-cli speakers accept)

## 1. OVERVIEW

The speakers accept command turns the name suggestion on one speaker label into a locked user name and keeps the review batch of that suggestion.

It does what the checkmark of a suggestion chip does in the app. An agent uses it after `speakers show` lists a suggestion that the operator confirmed.

---

## 2. HOW IT WORKS

The caller passes the meeting ID and `--label`, and may pass `--person`, `--route` and `--dry-run`. Without `--person` the command takes the one suggestion of the label. A label with several suggestions fails with `invalid_input` and "... has several suggestions.", and a label with none fails with "... has no suggestion to accept.". Both fixes ask for `--person` with an id from `speakers show`. A given person who is not a suggestion of the label fails with "... has no suggestion for that person.", unless the label already holds that person, and then `changed` is `false`, nothing is written, `after` equals `before` and `route` is the route that name is on, whatever `--route` asked for.

The route is the route of the chosen suggestion. A `--route` that names another route fails with `invalid_input`, "The suggestion on ... is on the ... route, not ....", and a fix that says to leave `--route` out or pass the suggestion's route. `SpeakerAssignmentService.accept` finds the suggestion again in the store and calls `confirmSpeaker` with its batch id, so the label holds a locked user name, its print teaches and a later `speakers review undo` of that batch removes the accept too. A suggestion that changed while the command ran fails with `invalid_input` and "The suggestion on ... changed while the command ran.", and a name another writer put on the label meanwhile fails with `invalid_input` and "The name on ... changed while the command ran, so nothing was written." That check compares the person, the source and the lock of the name the command read, so the same person's voice name confirmed by hand meanwhile also counts as a change. The store waits up to 5 seconds for a lock another connection holds, and after the write the command posts `com.muesli.speakerNamesChanged` for the running app.

The payload carries `action`, `meetingID`, `label`, `route`, `dryRun`, `changed`, `before`, `after`, `undo` and `undoNote`. `before` shows the suggestion with `state` `suggested`. No command brings a suggestion back, so `undo` is `null` and `undoNote` reads "No command restores a suggestion; run `muesli-cli speakers review run` again to propose names." `speakers clear` removes the accepted name but leaves the label without the suggestion. On a no-op both `undo` and `undoNote` are `null`. When the write landed but the label cannot be read back, the command still reports success, with the predicted `after` and a warning in `meta.warnings` that points at `speakers show`. With `--dry-run` the command opens the database read-only, prints `before`, the predicted `after`, `undo` and `undoNote`, and writes and posts nothing. A store failure exits 6 with `database_error`. A dry run against an older schema, where a table or a column is missing, fails the same way with a fix that says a dry run does not upgrade the schema, and a busy store or a broken file gets no such fix. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, as `speakers assign` describes, and its `command` reads `muesli-cli speakers accept`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1147: SpeakersAcceptCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 396: write picks the suggestion, refuses an ambiguous or missing one and predicts or writes the accept |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 59: accept confirms the suggested person and keeps the batch of the suggestion |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 829: confirmSpeaker writes the locked name with its batch id in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that accept makes a locked user name and keeps the batch, that a second accept changes nothing and that a person who is not the suggestion is refused |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-accept.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-reject.md](speakers-reject.md) - Says a label is not the suggested person
- [speakers-review-accept.md](speakers-review-accept.md) - Accepts every suggestion of a review batch
- [speaker-name-suggestions.md](../meetings-library/speaker-name-suggestions.md) - The suggestion chips of the app
