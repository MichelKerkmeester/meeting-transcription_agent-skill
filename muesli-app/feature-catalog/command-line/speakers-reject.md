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

It does what the xmark of a suggestion chip does in the app. The command has no undo command of its own: `speakers assign` to the same person clears the rejection, and the command prints that line as its `undo`.

---

## 2. HOW IT WORKS

The caller passes the meeting ID and `--label`, and may pass `--person`, `--route` and `--dry-run`. Without `--person` the command takes the one suggestion of the label, and otherwise the person whose name the label holds. A label with neither fails with `invalid_input`, "... has no suggestion or name to reject.", and a fix that asks for `--person`.

`changed` is `false` when that person is already rejected on the label and is not shown on it, and then nothing is written. Otherwise `SpeakerAssignmentService.reject` calls `rejectSpeaker`, which in one transaction records the rejection with its time, removes that person's suggestion or name from the label and turns the label's confirmed print for that person back to unconfirmed. A reserved label fails with `invalid_input`. The store waits up to 5 seconds for a lock another connection holds, and after the write the command posts `com.muesli.speakerNamesChanged` for the running app.

`after` is empty when the rejected person was the one the label showed, and equals `before` when the label shows someone else. `undo` is `muesli-cli speakers assign <id> --label '<label>' --person <id>`: `confirmSpeaker` drops the rejection and names the label. When the label still holds another person's name, `assign` refuses it, and only a `speakers rename` to the rejected person clears the rejection, which also changes the name. With `--dry-run` the command prints `before` and the predicted `after` and writes and posts nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 519: SpeakersRejectCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 173: write picks the person to reject, decides whether the label changes and prints the assign that undoes it |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 86: reject refuses a reserved label and records the rejection |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 694: rejectSpeaker records the rejection and removes the person's row from the label in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that reject retracts the suggestion, remembers the rejection and defaults to the suggested person, and that a dry run predicts the real run |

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
