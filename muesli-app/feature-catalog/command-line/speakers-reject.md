---
title: "Reject a speaker suggestion"
description: "The speakers reject command records that a speaker label of one meeting is not a given person, removes that person's suggestion or name from the label and stops the matcher proposing them there."
trigger_phrases:
  - "reject a speaker suggestion"
  - "muesli-cli speakers reject"
  - "not this person"
  - "speaker is not that person"
version: 1.0.0.0
---

# Reject a speaker suggestion (muesli-cli speakers reject)

## 1. OVERVIEW

The speakers reject command records that a speaker label of one meeting is not a given person, removes that person's suggestion or name from the label and stops the matcher proposing them there.

It does what the xmark of a suggestion chip does in the app. The command has no undo command of its own. It prints a `speakers assign` to the same person as its `undo` only when it took a name set by hand off the label, since that assign clears the rejection and puts the name back exactly.

---

## 2. HOW IT WORKS

The caller passes the meeting ID and `--label`, and may pass `--person`, `--route` and `--dry-run`. Without `--person` the command takes the one suggestion of the label, and otherwise the person whose name the label holds. A label with neither fails with `invalid_input`, "... has no suggestion or name to reject.", and a fix that asks for `--person`.

Without `--route` the rejection is recorded on the route of that person's own row on the label: the route of their name when they hold the name, and otherwise the route of their suggestion, as `speakers accept` takes the suggestion's route. A person with no row on the label is rejected on the label's route, and a `--route` the caller passes always wins. A reject is a change whenever the person still has a row on the label, a name or a suggestion on any route, even when they are already rejected on the route used, because the write removes their rows on every route. `changed` is `false` only when the person has no row on the label and is already rejected on the route used, and then nothing is written and `undo` and `undoNote` are `null`. Otherwise `SpeakerAssignmentService.reject` calls `rejectSpeaker`, which in one transaction records the rejection with its time, removes that person's suggestion or name from the label and turns the label's confirmed print for that person back to unconfirmed. A reserved label fails with `invalid_input`. Like the other write commands, a reject carries the name it read on the label, with its source and lock, into the write, so a name another writer put there meanwhile, or the same person's voice name confirmed by hand meanwhile, fails with `invalid_input` and "The name on ... changed while the command ran, so nothing was written." The store waits up to 5 seconds for a lock another connection holds, and after the write the command posts `com.muesli.speakerNamesChanged` for the running app.

When the rejected person was the one the label showed, `after` shows what the label keeps: another person's suggestion when one stays, and otherwise nothing. `after` equals `before` when the label shows someone else or nothing changed. A dry run predicts the same `after` the real reject reads back. When the write landed but the label cannot be read back, the command still reports success, with the predicted `after` and a warning in `meta.warnings` that points at `speakers show`. `undo` and `undoNote` print as `null` when they hold nothing. `undo` is printed only when running it puts the label back exactly, which holds for the rejection of a name set by hand, locked, outside any review and alone on its label, rejected on its own route, with no earlier rejection of that person there, no entry of that person among the names the meeting could not place, counting the entries the meeting's list hides, and its voice samples confirmed for that person on that route. It is then `muesli-cli speakers assign <id> --label '<label>' --person '<id>' --route <route>`, followed by the `--db-path` and `--support-dir` the call was given: `confirmSpeaker` drops the rejection and names the label again. Every other case leaves `undo` `null`, and `undoNote` says in one sentence what no command restores. A rejected suggestion reads "No command removes a rejection once it is recorded or restores the suggestion it retracted.", and a rejection of a person the label does not show reads "No command removes a rejection once it is recorded." A voice (automatic) name gets its own note. With `--dry-run` the command opens the database read-only, prints `before`, the predicted `after`, `undo` and `undoNote`, and writes and posts nothing. A store failure exits 6 with `database_error`. A dry run against an older schema, where a table or a column is missing, fails the same way with a fix that says a dry run does not upgrade the schema, and a busy store or a broken file gets no such fix. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, as `speakers assign` describes, and its `command` reads `muesli-cli speakers reject`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1164: SpeakersRejectCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 396: write picks the person to reject, decides whether the label changes and prints the assign that undoes it |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 94: reject refuses a reserved label and records the rejection |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 703: rejectSpeaker records the rejection and removes the person's row from the label in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that reject retracts the suggestion, remembers the rejection and defaults to the suggested person, and that a dry run predicts the real run, and "reject without --route takes the route of the person's own row on the label, and a person with a row is always a change" |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-reject.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-accept.md](speakers-accept.md) - Accepts the suggestion instead
- [speakers-assign.md](speakers-assign.md) - Names the label and clears the rejection
- [speakers-review-reject.md](speakers-review-reject.md) - Rejects every suggestion of a review batch
