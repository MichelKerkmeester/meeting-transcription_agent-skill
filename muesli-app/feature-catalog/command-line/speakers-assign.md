---
title: "Name a speaker label"
description: "The speakers assign command names a speaker label of one meeting that has no name yet, locks it and makes its voice teaching evidence, as the label menu of the app does. With --create it first adds a person for a name nobody has."
trigger_phrases:
  - "name a speaker label"
  - "muesli-cli speakers assign"
  - "assign a person to a speaker"
  - "name a speaker from the command line"
version: 1.0.0.0
---

# Name a speaker label (muesli-cli speakers assign)

## 1. OVERVIEW

The speakers assign command names a speaker label of one meeting that has no name yet, locks it and makes its voice teaching evidence, as the label menu of the app does. With --create it first adds a person for a name nobody has.

An agent uses it to put a person on a `Speaker N` or `Local speaker N` label of a past meeting. The saved transcript keeps its labels and the name applies at read time, so every surface that resolves names shows it.

---

## 2. HOW IT WORKS

The caller passes the meeting ID, `--label` and `--person`, and may pass `--create`, `--route` and `--dry-run`. `SpeakerCLI.runWrite` checks the database and parses `--route`, which takes `system`, `microphone` or `mixed` and defaults to the route the label already has. `SpeakerCLI.write` then refuses an unknown meeting with `not_found`, a label that is not a numbered speaker label with `invalid_input` and "... is not a speaker label that can carry a person.", and a label the meeting does not have with `not_found` and a fix that lists the labels it has.

`resolvePerson` takes a person id first and otherwise one exact display name compared without case or accents. No match fails with `not_found`, `No person is called "<name>".`, and a fix that names `speakers people --query` with the query quoted as one shell word and the `--db-path` and `--support-dir` the call was given, and adds "or pass --create to add a person with this name" unless the value has the shape of a person id (it starts with `person:`, `manual:`, `contact:`, `calendar:` or `email:`). Two people with that name fail with `invalid_input` and their ids. When `--person` is an address or a number, neither the message nor the fix repeats it: no match reads "No person has that name or address." with a fix that names `speakers people`. A label that already holds a name fails with `invalid_input`, "... is already named (person ...).", and a fix that names `speakers rename` or `speakers clear`.

With `--create`, `resolvePersonOrNew` reads `--person` in this order. An exact person id uses that person. A value with the shape of a person id that names nobody, such as an id a printed undo deleted, fails with `not_found`, exit status 3, `No person is called "<value>".` (or "No person has that name or address." when the value also holds an address, which is then not printed back) and the fix "--create takes a name, never a person id. Run `muesli-cli speakers people` to find the id.", with the call's `--db-path` and `--support-dir` after `people`, so an id is never made into a display name. A value that is an address or a phone number fails with `invalid_input`, exit status 4, "--create takes a name, never an address or a phone number." and a fix that names `speakers people`, and the value is never printed back. A value nobody has that is a numbered speaker label, such as `Speaker 2` or `Local speaker 3`, or a reserved label (`You`, `Others`, `Local speaker`, `Multiple speakers` or `Unknown speaker`), matched exactly after trimming, case included, fails with `invalid_input`, exit status 4, `--create takes a person's name, never a speaker label such as "<value>".` and the fix ``Pass the person's real name, or an id from `muesli-cli speakers people`.``, with the call's `--db-path` and `--support-dir` after `people`, before anything is written, so a transcript never shows another speaker's lines under a person named after a label. A person who already has such a name is still found by it and used. One person with that name, compared without case or accents, uses that person and nothing is created, and two or more fail with the same `invalid_input` and their ids as without `--create`. Only a name nobody has makes a new person, with the trimmed name. The write then goes through `DictationStore.confirmSpeakerAsNewPerson`, which in one transaction adds the person to the meeting's people as a manual participant, the rows the app's **Add person** makes for a typed name, and names the label after them as below. When the name write fails, for example because the label changed meanwhile, the person and the participant are taken back with it and nothing is written. `--create` does not loosen the label checks: a named label is still refused. Inside the same transaction, before it makes the person, `confirmSpeakerAsNewPerson` checks the name again against every person's display name, compared without case or accents. A person of that name the app added after the command read the people makes the write fail with `invalid_input`, exit status 4, "A person with that name was added while the command ran, so nothing was written." and the fix "Run the command again: with --create it then names the label after that person.", so no second person is made, and the message does not repeat the name. Adding the person to the meeting's people, and taking them out again with the printed undo below, writes the same participant rows the app's own **Add person** and remove write. Those rows fire the app's chat triggers: a chat whose title was made automatically from an answer that cites the meeting has its title reset to "New chat", and a chat whose rolling summary draws on the meeting loses that summary. The app's **Add person** has the same effect, and the printed undo does not bring the title or the summary back. The running app learns of the write only through the speaker names notice below. An open meeting's list of people listens for another notice, so it may show the new person only after the meeting is opened again.

Any other assign goes through `SpeakerAssignmentService.assign` to `confirmSpeaker`, and a create runs the same name write. One transaction writes a locked user name, marks the label's voice print on that route as confirmed so it teaches, removes a name the label holds on another route and removes an earlier rejection of that person on the label. The store waits up to 5 seconds for a lock another connection holds, so the write is safe while Muesli runs. After the write `SpeakerNameChanges.postAcrossProcesses` posts `com.muesli.speakerNamesChanged`, and the running app relays it so an open meeting view and the People page read again.

The `SpeakerWritePayload` carries `action`, `meetingID`, `label`, `route`, `dryRun`, `changed`, `before`, `after`, `undo`, `undoNote`, `createdPerson` and `removedPerson`. `createdPerson` holds the `personID` and `name` of the person `--create` makes, with `personID` `null` in a dry run, and is `null` when the write makes nobody. `removedPerson` is always `null` for an assign, which takes no `--remove-person`. `before` and `after` each hold `personID`, `name`, `state` (`applied` or `suggested`), `locked` and `source`, and `after` is read back from the store. A field of `before` or `after` with no value, such as the `state` of a label with no name, is left out of the JSON, while `undo`, `undoNote`, `createdPerson` and `removedPerson` always print, as `null` when they hold nothing. The write carries the name the command read on the label, with its source and lock, and the store compares all three inside the transaction. A name another writer put on the label after the read, or a voice name of the same person confirmed by hand meanwhile, fails the write with `invalid_input` and "The name on ... changed while the command ran, so nothing was written." When the write landed but the label cannot be read back, the command still reports success: `after` shows the predicted label and `meta.warnings` holds "The write was made, but the label could not be read back, so after shows the predicted label." with a pointer to `speakers show`.

`undo` is printed only when running it puts the label back exactly: its person, state, lock, source, suggestions, rejections and confirmed voice samples. For an assign that is `muesli-cli speakers clear <id> --label '<label>'`, followed by the `--db-path` and `--support-dir` the call was given, so it reaches the same database. It is printed only on a label that held nothing the assign removes or changes: no suggestion, no rejection of that person, no voice sample tied to a person or confirmed, and the person was not among the names the meeting could not place, counting the entries the meeting's list hides. Otherwise `undo` is `null` and `undoNote` says in one sentence what no command restores, such as "No command restores a suggestion; run `muesli-cli speakers review run` again to propose names."

After an assign that created a person, `undo` is `muesli-cli speakers clear <id> --label '<label>' --remove-person '<new person id>'`, followed by the same `--db-path` and `--support-dir`, so running it clears the label and deletes the person it made when nothing else uses them. When something else uses them by then, such as another label the operator named after them, the clear still goes ahead and keeps the person, as [speakers-clear.md](speakers-clear.md) describes. It is printed under the same rule. When the label part has no exact undo, `undo` is `null` and `undoNote` adds "The person this write creates is kept, because no command takes the rest of the write back." A dry run of a create prints `undo` `null`, because the person has no id yet, and an `undoNote` that says the real run prints an undo that also removes that person.

With `--dry-run` the command opens the database read-only, prints `before`, the predicted `after`, `undo` and `undoNote`, and writes and posts nothing, the person a `--create` would make included. The predicted `after` of a create holds the typed name and no `personID`. A dry run does not upgrade the schema, so against an older schema, where a table or a column is missing, it fails with `database_error`, exit status 6, and the fix "A dry run does not upgrade the schema. Run the command once without --dry-run, or open Muesli, then try again." Any other store failure, such as a busy store or a file that is not a database, also exits 6 with `database_error` and without that fix.

Every refusal prints the JSON failure envelope on stdout with `ok` `false` and exits with the status of its code: 3 for `not_found`, 4 for `invalid_input`, 5 for `database_unavailable` when no database is at the path and 6 for `database_error`. The envelope's `command` names only the subcommand, `muesli-cli speakers assign`, and never repeats the arguments. A call the parser refuses, such as one without `--label`, is `invalid_input` with exit status 4 and the fix "Run `muesli-cli spec` for valid usage.", and its message never repeats a `--person` value or an address. An assign takes no `--remove-person`, so the parser refuses it. `--help` prints the usage text as before.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1093: SpeakersAssignCommand declares the command, its label, person and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 396: write checks the meeting, the label and the person, predicts or writes the change and builds the payload |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 835: resolvePerson turns a person id or an exact name into one id |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign refuses a reserved label and confirms the person |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 829: confirmSpeaker writes the locked name, confirms the print and drops the rejection in one transaction |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 160: postAcrossProcesses posts the notice the running app relays |
| `native/muesli-native/sources/muesli-native-app/speaker-name-change-relay.swift` | Shared | line 10: SpeakerNameChangeRelay turns the notice from the command line into the in-process name change |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks the lock, the teaching print and the one notice of an assign, the refusal of a named label, the dry run against the real run, the person lookup, the refused labels and the printed undo, and "--create refuses a speaker label or a reserved label nobody has as a name, writes nothing, and still makes a person from a name" |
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
