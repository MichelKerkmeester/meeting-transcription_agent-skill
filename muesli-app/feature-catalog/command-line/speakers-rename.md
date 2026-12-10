---
title: "Rename a speaker label"
description: "The speakers rename command moves a speaker label of one meeting that already holds a name to another person, with the same lock and teaching rules as a first name. --create adds a person for a name nobody has, and --remove-person deletes the person the label leaves when nothing else uses them."
trigger_phrases:
  - "rename a speaker label"
  - "muesli-cli speakers rename"
  - "change the person on a speaker"
  - "wrong speaker name"
version: 1.0.0.0
---

# Rename a speaker label (muesli-cli speakers rename)

## 1. OVERVIEW

The speakers rename command moves a speaker label of one meeting that already holds a name to another person, with the same lock and teaching rules as a first name. --create adds a person for a name nobody has, and --remove-person deletes the person the label leaves when nothing else uses them.

An agent uses it when a label carries the wrong person. A label with no name takes `speakers assign` instead, so a rename never names a label by accident.

---

## 2. HOW IT WORKS

The caller passes the meeting ID, `--label` and `--person`, and may pass `--create`, `--remove-person`, `--route` and `--dry-run`. The checks are those of `speakers assign`: the meeting, a numbered speaker label the meeting has, a `--route` of `system`, `microphone` or `mixed`, and a person found by id or by one exact name, whose `not_found` fix also offers `--create` unless the value has the shape of a person id. A label with no name fails with `invalid_input`, "... has no name to rename.", and a fix that names `speakers assign`.

`--create` works as `speakers assign` describes: an id or the one person with that name is used, an id-shaped value that names nobody is `not_found`, an address or a phone number is refused without being printed back, a numbered speaker label or a reserved label nobody has is refused with `invalid_input`, exit status 4, and `--create takes a person's name, never a speaker label such as "<value>".` before anything is written, and only a name nobody has makes a new person, added to the meeting's people and named on the label in one transaction through `DictationStore.confirmSpeakerAsNewPerson`. That transaction checks the name again, so a person of the same name the app adds between the read and the write makes the write fail with `invalid_input` and "A person with that name was added while the command ran, so nothing was written.", and nothing is written. An open meeting's list of people may show the new person only after the meeting is opened again. The create and its undo touch the meeting's people, which fires the app's chat triggers, as `speakers assign` describes.

`--remove-person <person-id>` takes the id of the person the label has now. In the same transaction, after the rename, the store removes that person from the meeting's people, every row of theirs in this meeting, and deletes them, but only when nothing else refers to them: no participant row in another meeting, no calendar attendee row in this one, no address, no contact or calendar identifier, no name or suggestion on another label or route, no voice print, rejection or unplaced name and no people merge. A person who came from a contact or a calendar is never deleted. The check is the one `speakers remove-person` makes, with the rows of this meeting's people that are not a calendar attendee's left out, and what it does here is unchanged. When anything still uses the person, the rename goes ahead all the same and the person is kept, with their place in the meeting's people: `removedPerson` is `null`, `changed` is `true`, and `meta.warnings` holds "Person <id> was kept, because something else still uses them: another meeting, another label or route of this meeting, a voice print, a rejection, an unplaced name, an address or contact link, or a people merge. The label was changed all the same, and the person keeps their place in this meeting's people." A name the app changed on the label meanwhile still fails the write as below, and the person is not touched. An id other than the label's person fails with `invalid_input` and "--remove-person must be the id of the person <label> is named after.", with a fix that names `speakers show`, and the value is never printed back. With `--create` it fails with "--remove-person cannot be combined with --create." and the fix "Make the two writes one after the other.", a check made after the id check. A rename to the person the label already has fails with "--remove-person cannot name the person the label keeps." This option is how the printed undo of a `rename --create` takes the created person back.

When the label already holds that person, `changed` is `false`, nothing is written, `after` equals `before`, `undo` and `undoNote` are `null`, and `route` is the route the name is on, whatever `--route` asked for. Otherwise `SpeakerAssignmentService.assign` calls `confirmSpeaker` in one transaction, and a create or a `--remove-person` goes to the store directly so the person change shares that transaction: the label gets the new person as a locked user name, its voice print on that route is confirmed for that person and an earlier rejection of that person on the label goes. The write carries the name the command read, with its source and lock, so a name another writer put on the label after the read, or the same person's voice name confirmed by hand meanwhile, fails the write with `invalid_input`, and nothing is written. When the write landed but the label cannot be read back, the command still reports success, with the predicted `after` and a warning in `meta.warnings` that points at `speakers show`. The store waits up to 5 seconds for a lock another connection holds. After the write the command posts `com.muesli.speakerNamesChanged`, which the running app relays to its open views.

The payload carries `action`, `meetingID`, `label`, `route`, `dryRun`, `changed`, `before`, `after`, `undo`, `undoNote`, `createdPerson` and `removedPerson`, and the last four print as `null` when they hold nothing. `createdPerson` holds the `personID`, `null` in a dry run, and the `name` of the person `--create` makes. `removedPerson` holds the `personID` and the `name` of the person `--remove-person` deletes, or would delete in a dry run, with `name` `null` when the stored name is an address or a number, and is `null` when the real run kept the person. `before` holds the person the label had. `undo` is printed only when running it puts the label back exactly, which holds for a name set by hand, locked, outside any review and alone on its label, renamed on its own route. It is then `muesli-cli speakers rename <id> --label '<label>' --person '<previous id>' --route <route>`, followed by the `--db-path` and `--support-dir` the call was given. A voice (automatic) name, a name accepted from a review, a label with rows on another route, a move to another route, a rejection or unplaced name of the new person that the rename removes, a rejection of the first person on that route or an unplaced-name entry of the first person, which the undo would remove, or a voice sample not confirmed for the first person, each leaves `undo` `null` with an `undoNote` that says what no command restores. The unplaced names count the entries the meeting's list hides. After a rename that created a person, the printed `undo` is the rename back with `--remove-person '<new person id>'` added before the `--db-path` and `--support-dir`, so it also deletes the person. When the label part has no exact undo, `undoNote` adds "The person this write creates is kept, because no command takes the rest of the write back.", and a dry run of a create prints `undo` `null` with an `undoNote` that says the real run prints one. A rename that removed a person prints `undo` `null` and an `undoNote` that says no command brings back a removed person. When the label change itself has no exact undo, its own note comes first, followed by one space and the removed-person note, so the note still names what the rename loses on the label, such as "No command restores the voice samples of this label to how they were. No command brings back a removed person; `--create` makes a new person with another id." A rename that kept the person prints the undo the same rename would print without `--remove-person`, under the same exactness rules, so `null` with its usual `undoNote` when it would not be exact. A dry run with `--remove-person` prints `undo` `null` and the same `undoNote` as the real run that removes the person. With `--dry-run` the command opens the database read-only, prints `before`, the predicted `after`, `undo` and `undoNote`, and writes and posts nothing, a created or removed person included. A dry run with `--remove-person` does not check whether anything else uses the person, and `meta.warnings` says so and that the real run removes them only when nothing else does, and otherwise keeps them, still changes the label and prints the undo of that label change. A store failure exits 6 with `database_error`. A dry run against an older schema, where a table or a column is missing, fails the same way with a fix that says a dry run does not upgrade the schema, and a busy store or a broken file gets no such fix. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, as `speakers assign` describes, and its `command` reads `muesli-cli speakers rename`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1112: SpeakersRenameCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 396: write refuses a label with no name, skips a rename to the same person and prints the undo to the previous person |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign confirms the new person on the label |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 829: confirmSpeaker replaces the name and confirms the print in one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that a rename moves the label and prints the command that puts the first person back, and that a label with no name is refused, and "--create refuses a speaker label or a reserved label nobody has as a name, writes nothing, and still makes a person from a name" and "--remove-person keeps the note of a label change no command takes back, ahead of the removed-person note, in a dry run and a real one" |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-rename.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-assign.md](speakers-assign.md) - Names a label that has no name yet
- [speakers-show.md](speakers-show.md) - Shows the name a label holds
