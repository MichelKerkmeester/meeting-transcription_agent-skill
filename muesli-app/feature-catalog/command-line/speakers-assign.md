---
title: "Name a speaker label"
description: "The speakers assign command names a speaker label of one meeting that has no name yet, locks it and makes its voice teaching evidence, as the label menu of the app does."
trigger_phrases:
  - "name a speaker label"
  - "muesli-cli speakers assign"
  - "assign a person to a speaker"
  - "name a speaker from the command line"
version: 1.0.0.0
---

# Name a speaker label (muesli-cli speakers assign)

## 1. OVERVIEW

The speakers assign command names a speaker label of one meeting that has no name yet, locks it and makes its voice teaching evidence, as the label menu of the app does.

An agent uses it to put a person on a `Speaker N` or `Local speaker N` label of a past meeting. The saved transcript keeps its labels and the name applies at read time, so every surface that resolves names shows it.

---

## 2. HOW IT WORKS

The caller passes the meeting ID, `--label` and `--person`, and may pass `--route` and `--dry-run`. `SpeakerCLI.runWrite` checks the database and parses `--route`, which takes `system`, `microphone` or `mixed` and defaults to the route the label already has. `SpeakerCLI.write` then refuses an unknown meeting with `not_found`, a label that is not a numbered speaker label with `invalid_input` and "... is not a speaker label that can carry a person.", and a label the meeting does not have with `not_found` and a fix that lists the labels it has.

`resolvePerson` takes a person id first and otherwise one exact display name compared without case or accents. No match fails with `not_found` and a fix that names `speakers people --query`, and two people with that name fail with `invalid_input` and their ids. A label that already holds a name fails with `invalid_input`, "... is already named (person ...).", and a fix that names `speakers rename` or `speakers clear`.

The write goes through `SpeakerAssignmentService.assign` to `confirmSpeaker`. One transaction writes a locked user name, marks the label's voice print on that route as confirmed so it teaches, removes a name the label holds on another route and removes an earlier rejection of that person on the label. The store waits up to 5 seconds for a lock another connection holds, so the write is safe while Muesli runs. After the write `SpeakerNameChanges.postAcrossProcesses` posts `com.muesli.speakerNamesChanged`, and the running app relays it so an open meeting view and the People page read again.

The `SpeakerWritePayload` carries `action`, `meetingID`, `label`, `route`, `dryRun`, `changed`, `before`, `after` and `undo`. `before` and `after` each hold `personID`, `name`, `state` (`applied` or `suggested`), `locked` and `source`, and `after` is read back from the store. A field with no value, such as the `state` of a label with no name, is left out of the JSON. `undo` is `muesli-cli speakers clear <id> --label '<label>'`. With `--dry-run` the command reads the label, prints `before` and the predicted `after` and writes and posts nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 452: SpeakersAssignCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 173: write checks the meeting, the label and the person, predicts or writes the change and builds the payload |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 338: resolvePerson turns a person id or an exact name into one id |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign refuses a reserved label and confirms the person |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 785: confirmSpeaker writes the locked name, confirms the print and drops the rejection in one transaction |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 154: postAcrossProcesses posts the notice the running app relays |
| `native/muesli-native/sources/muesli-native-app/speaker-name-change-relay.swift` | Shared | line 10: SpeakerNameChangeRelay turns the notice from the command line into the in-process name change |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks the lock, the teaching print and the one notice of an assign, the refusal of a named label, the dry run against the real run, the person lookup, the refused labels and the printed undo |
| `native/muesli-native/tests/muesli-tests/speaker-cross-process-tests.swift` | Automated test | `SpeakerCrossProcessTests` checks that the relay passes the notice on and that a write waits for a lock another connection holds and then lands |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-assign.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-rename.md](speakers-rename.md) - Changes the person on a named label
- [speakers-clear.md](speakers-clear.md) - Removes the name, the undo of this command
- [name-a-speaker.md](../meetings-library/name-a-speaker.md) - Naming a speaker in the app
