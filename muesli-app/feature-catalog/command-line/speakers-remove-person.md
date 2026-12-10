---
title: "Remove an unused person"
description: "The speakers remove-person command deletes a person nothing in the library refers to, given by id or exact name. When anything still refers to them it refuses, writes nothing and lists what does by kind, count and meeting."
trigger_phrases:
  - "remove an unused person"
  - "muesli-cli speakers remove-person"
  - "delete a person"
  - "remove a leftover person"
version: 1.0.0.0
---

# Remove an unused person (muesli-cli speakers remove-person)

## 1. OVERVIEW

The speakers remove-person command deletes a person nothing in the library refers to, given by id or exact name. When anything still refers to them it refuses, writes nothing and lists what does by kind, count and meeting.

An agent uses it to take away a person that is left over, such as a typed name that was removed from a meeting's people in the app and is no longer in any meeting. A person in use stays, and the refusal says what to do first or why removing them would not hold.

---

## 2. HOW IT WORKS

`muesli-cli speakers remove-person <person>` takes the person as its one argument, and may take `--dry-run` and the global `--db-path` and `--support-dir`. `<person>` is found as `--person` is in the other speakers writes: an exact person id, or else the one person with that exact name, compared without regard to case or accents. A name several people share fails with `invalid_input` and "More than one person is called \"<name>\": <id>, <id>.", and an id or a name that matches nobody exits 3 with `not_found` and "No person is called \"<name>\"." A value that is an address or a phone number is never printed back, and when it matches nobody the message reads "No person has that name or address." A blank value fails with `invalid_input` and "remove-person needs a person id or an exact name." `speakers people` lists only people with a place in a meeting that is not deleted, so a person this command can remove is not in that list: pass their exact name, or the id an earlier command printed.

`personRemovalCheck` reads whether the person exists and everything that refers to them, through `personUses`, the one in-use query that `--remove-person` of `speakers clear` and `speakers rename` shares. It counts, by kind: `meetingPeople`, a place in any meeting's people as a typed name or a contact, `calendarAttendee`, a calendar attendee's row, the hidden row of an attendee removed from a meeting's list included, `address`, `contactIdentifier`, `calendarIdentifier`, `emailIdentifier` and `otherIdentifier`, a link to a source other than a typed name, `appliedName` and `suggestion` on a speaker label, `voicePrint`, `rejection`, `unplacedName` and `peopleMerge`, a people merge as its target or its source or a row its undo keeps. A kind the code does not know counts as `otherIdentifier`, so the check never lets a person go by mistake. When any kind is found, the command fails with `invalid_input`, exit 4, writes nothing and reads "Person <id> is still in use, so nothing was removed: <kind> <count> (meeting <id> | meetings <id>, <id>), ...", with the meeting ids for each kind that belongs to a meeting, for example "meetingPeople 1 (meeting 42), contactIdentifier 1." The fix joins one sentence per kind found. A place in a meeting's people gets "Remove them from the people of meeting <id> in the app first, then run the command again." A calendar attendee or a calendar or email link is refused because the next calendar sync of the meeting adds the attendee to its people again as a new person, and the hidden row of a removed attendee is what keeps them out. A contact link is refused because adding the contact again would make a new person, and an address because the address and where it came from would be lost. A speaker use points at `speakers show <meeting-id>`, and a people merge is refused because its record, kept even after an undo, needs the person. When nothing refers to the person, `removeUnusedPerson` deletes them together with their typed-name identifiers, through the same removal the undo of an `assign --create` uses, with no meeting left out of the check.

The payload's `data` carries `action` (`remove-person`), `dryRun`, `changed`, always `true`, `removedPerson` with the `personID` and the `name`, `nameIsIdentifier`, `identifiersRemoved`, `undo` and `undoNote`. `name` is `null` and `nameIsIdentifier` is `true` when the stored name is only an address or a phone number. `identifiersRemoved` is `[{"kind": "typedName", "count": <n>}]`, or `[]` when the person has no typed-name identifier, and no other kind can appear, since any other identifier refuses. `undo` is always `null`. `undoNote` reads "No command brings back a removed person; `--create` makes a new person with another id. Muesli keeps no backup of its own: to keep a way back, copy the database named in meta.dbPath before the real run, with Muesli quit or with `sqlite3 <db> '.backup <copy>'`." With `--dry-run` the command opens the database read-only, does not upgrade the schema, runs the full check and prints the same fields with `dryRun` `true`, and writes and posts nothing. A dry run against an older schema, where a table or a column is missing, exits 6 with a fix that says a dry run does not upgrade the schema. `meta.warnings` holds only the schema upgrade warnings of a real run.

Exit codes: 0 when the person was removed or a dry run would remove them, 3 `not_found` when no person matches or the person was removed while the command ran ("Person <id> was removed while the command ran.", with the fix ``Run `muesli-cli speakers people` to see who is left.`` and the call's `--db-path` and `--support-dir` after `people`, and no notice posted), 4 `invalid_input` for a person in use, a shared name, a blank person and a call the parser refuses, 5 `database_unavailable` when no database is at the path and 6 `database_error` for a store failure. Every refusal prints the JSON failure envelope on stdout with `ok` `false`, and its `command` reads `muesli-cli speakers remove-person`.

The refusal names the person by id only, and never prints the stored name, an address, an identifier value, a voice print or a vector. A parse error never repeats the person it was given, the positional value included, because `withoutPrivateValues` hides every word after `remove-person` that is no option and no store path.

The command is safe while Muesli runs. `removeUnusedPerson` runs in one transaction that waits up to 5 seconds for a lock another connection holds, and runs the check again inside it, so a use the app adds after the read makes the command refuse with "Person <id> came into use while the command ran, so nothing was removed: ..." and write nothing, and a person another process removed after the read exits 3 with `not_found`, as above, and posts nothing. Only after a removal does the command post `com.muesli.speakerNamesChanged`, which the running app relays, so the People page and an open meeting view read again. A dry run and a refusal post nothing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1182: SpeakersRemovePersonCommand declares the command, its person argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 374: runRemovePerson opens the store read-only for a dry run, skips the schema upgrade then and posts the notice after a removal |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 323: removePerson finds the person, checks, predicts, removes and checks again for a use added meanwhile |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 295: personInUse builds the refusal from kinds, counts and meeting ids |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 306: removalFix joins one sentence per kind of use |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 244: SpeakerRemovePersonPayload prints the removed person, the identifiers and the null undo |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 968: withoutPrivateValues hides the person of a parse error |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 2340: personRemovalCheck reads whether the person exists, their uses and their typed-name identifiers |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 2349: removeUnusedPerson checks again and removes in one transaction |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 2377: personUses is the one query of everything that refers to a person |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 2419: removeTypedNamePerson deletes the person and their identifiers when nothing refers to them |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-remove-person-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks "remove-person removes an unused person by id or by exact name, with their typed-name identifier, and tells the app once", "a dry run of remove-person writes nothing, byte for byte, tells nobody and predicts the real run", "remove-person refuses a person any one use still refers to, writes nothing, and names the kind, the count and the meeting but nothing private", "a person in another meeting's people is refused with every meeting id and the fix to remove them there first", "a calendar attendee, a contact and an address are refused with the reason removing them would not hold or would lose data", "remove-person refuses a name several people share with their ids, and never echoes an address or a number", "a use another process adds between the read and the write makes remove-person refuse and write nothing", "a person another process removes between the read and the write is not found, and remove-person tells nobody", "remove-person parses its person and --dry-run, is registered under speakers and is listed in the spec", "a parse failure of remove-person never repeats the person it was given" and "the undo note of remove-person reads as written" |
| `native/muesli-native/tests/muesli-tests/speaker-cli-binary-tests.swift` | Automated test | `SpeakerCLIBinaryTests` checks "remove-person runs as a command: a dry run, a refusal, not found and the real run each with their exit status and envelope, and no address is echoed" |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-remove-person.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-people.md](speakers-people.md) - Lists the people who have a place in a meeting
- [speakers-clear.md](speakers-clear.md) - Its `--remove-person` shares this command's in-use check
- [speakers-rename.md](speakers-rename.md) - Its `--remove-person` shares this command's in-use check
