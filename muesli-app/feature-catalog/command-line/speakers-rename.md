---
title: "Rename a speaker label"
description: "The speakers rename command moves a speaker label of one meeting that already holds a name to another person, with the same lock and teaching rules as a first name."
trigger_phrases:
  - "rename a speaker label"
  - "muesli-cli speakers rename"
  - "change the person on a speaker"
  - "wrong speaker name"
version: 1.0.0.0
---

# Rename a speaker label (muesli-cli speakers rename)

## 1. OVERVIEW

The speakers rename command moves a speaker label of one meeting that already holds a name to another person, with the same lock and teaching rules as a first name.

An agent uses it when a label carries the wrong person. A label with no name takes `speakers assign` instead, so a rename never names a label by accident.

---

## 2. HOW IT WORKS

The caller passes the meeting ID, `--label` and `--person`, and may pass `--route` and `--dry-run`. The checks are those of `speakers assign`: the meeting, a numbered speaker label the meeting has, a `--route` of `system`, `microphone` or `mixed`, and a person found by id or by one exact name. A label with no name fails with `invalid_input`, "... has no name to rename.", and a fix that names `speakers assign`.

When the label already holds that person, `changed` is `false`, nothing is written and the payload carries no `undo`. Otherwise `SpeakerAssignmentService.assign` calls `confirmSpeaker` in one transaction: the label gets the new person as a locked user name, its voice print on that route is confirmed for that person and an earlier rejection of that person on the label goes. The store waits up to 5 seconds for a lock another connection holds. After the write the command posts `com.muesli.speakerNamesChanged`, which the running app relays to its open views.

The payload carries `action`, `meetingID`, `label`, `route`, `dryRun`, `changed`, `before`, `after` and `undo`. `before` holds the person the label had, and `undo` is `muesli-cli speakers rename <id> --label '<label>' --person <previous id>`. With `--dry-run` the command prints `before` and the predicted `after` and writes and posts nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 469: SpeakersRenameCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 173: write refuses a label with no name, skips a rename to the same person and prints the undo to the previous person |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign confirms the new person on the label |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 785: confirmSpeaker replaces the name and confirms the print in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that a rename moves the label and prints the command that puts the first person back, and that a label with no name is refused |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-rename.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-assign.md](speakers-assign.md) - Names a label that has no name yet
- [speakers-show.md](speakers-show.md) - Shows the name a label holds
