---
title: "Clear a speaker name"
description: "The speakers clear command removes the name from a speaker label of one meeting, and the label's voice print stops teaching. It is the printed undo of an assign on a label that held nothing else, and with --remove-person the undo of an assign --create."
trigger_phrases:
  - "clear a speaker name"
  - "muesli-cli speakers clear"
  - "remove a speaker name"
  - "undo a speaker assign"
version: 1.0.0.0
---

# Clear a speaker name (muesli-cli speakers clear)

## 1. OVERVIEW

The speakers clear command removes the name from a speaker label of one meeting, and the label's voice print stops teaching. It is the printed undo of a `speakers assign` on a label that held nothing else, and with `--remove-person` the undo of a `speakers assign --create`.

An agent uses it to take back a name, or runs it as the `undo` line that such an assign printed. The label then reads its generic `Speaker N` again.

---

## 2. HOW IT WORKS

The caller passes the meeting ID and `--label`, and may pass `--remove-person`, `--route` and `--dry-run`. The command takes no `--person`. The checks are those of the other write commands: the meeting, a numbered speaker label the meeting has and a `--route` of `system`, `microphone` or `mixed`, which defaults to the route the label has.

`changed` is `true` when the label holds an applied name, and `false` otherwise, and then nothing is written. A label with only a suggestion therefore keeps its suggestion: `changed` is `false`, `after` equals `before` and `undo` and `undoNote` are `null`. `SpeakerAssignmentService.clear` calls `clearSpeakerName`, which in one transaction removes the applied name of the label on every route and the suggestions of the label on the chosen route, and turns a confirmed voice print of the label back to unconfirmed, so the next match cannot put the name back from it. A suggestion on another route stays, and the label then shows it. The write carries the name the command read, with its source and lock, so a name another writer put on the label after the read, or the same person's voice name confirmed by hand meanwhile, fails the write with `invalid_input`, and nothing is written. When the write landed but the label cannot be read back, the command still reports success, with the predicted `after` and a warning in `meta.warnings` that points at `speakers show`. The store waits up to 5 seconds for a lock another connection holds. After the write the command posts `com.muesli.speakerNamesChanged`, which the running app relays to its open views.

`--remove-person <person-id>` takes the id of the person the label is named after, and the printed undo of an `assign --create` passes the person that assign made. The clear then calls `clearSpeakerName` on the store directly, and the same transaction, after the clear, removes that person from the meeting's people, every row of theirs in this meeting, and deletes them, but only when nothing else refers to them: no participant row in another meeting, no calendar attendee row in this one, no address, no contact or calendar identifier, no name or suggestion on another label or route, no voice print, rejection or unplaced name and no people merge. A person who came from a contact or a calendar is never deleted. The check is the one `speakers remove-person` makes, with the rows of this meeting's people that are not a calendar attendee's left out, and what it does here is unchanged. When anything still uses the person, the clear goes ahead all the same and the person is kept, with their place in the meeting's people: `removedPerson` is `null`, `changed` is `true`, and `meta.warnings` holds "Person <id> was kept, because something else still uses them: another meeting, another label or route of this meeting, a voice print, a rejection, an unplaced name, an address or contact link, or a people merge. The label was changed all the same, and the person keeps their place in this meeting's people." A name the app changed on the label meanwhile still fails the write, and the person is not touched. Taking the person out of the meeting's people fires the app's chat triggers, as `speakers assign` describes. An id other than the label's person, or a label with no name, fails with `invalid_input` and "--remove-person must be the id of the person <label> is named after.", with a fix that names `speakers show`, and the value is never printed back. The payload's `removedPerson` holds the `personID` and the `name`, `null` when the stored name is an address or a number, and is `null` when the real run kept the person. `createdPerson` is always `null` for a clear.

`undo`, `undoNote`, `createdPerson` and `removedPerson` print as `null` when they hold nothing. `undo` is printed only when running it puts the label back exactly, which holds for a name set by hand, locked, outside any review and alone on its label, with no rejection of that person on its route, no entry of that person among the names the meeting could not place, counting the entries the meeting's list hides, its voice samples on that route confirmed for that person and none confirmed on another route. Otherwise naming the person again would not bring the samples, the rejection or the unplaced-name entry back as they were. It is then `muesli-cli speakers assign <id> --label '<label>' --person '<previous id>' --route <route>`, the route the name was on whatever route the clear named, followed by the `--db-path` and `--support-dir` the call was given. It locks and confirms the name again. A voice (automatic) name, a name accepted from a review or a label with rows on another route leaves `undo` `null`, and `undoNote` says in one sentence what no command restores. A clear that removed a person prints `undo` `null` and an `undoNote` that says no command brings back a removed person and that `--create` makes a new person with another id. When the clear itself has no exact undo, its own note comes first, followed by one space and the removed-person note, such as "No command restores the voice samples of this label to how they were. No command brings back a removed person; `--create` makes a new person with another id." A clear that kept the person prints the undo the same clear would print without `--remove-person`, under the rules above, so `null` with its usual `undoNote` when it would not be exact. With `--dry-run` the command opens the database read-only, prints `before`, the predicted `after`, `undo` and `undoNote`, and writes and posts nothing. The predicted `after` is empty, or shows the suggestion on another route that the clear leaves, as the read-back of a real clear would. A dry run with `--remove-person` sets `removedPerson`, prints `undo` `null` with the same `undoNote` as the real run that removes the person, and does not check whether anything else uses the person. `meta.warnings` says so, and that the real run removes them only when nothing else does, and otherwise keeps them, still changes the label and prints the undo of that label change. A store failure exits 6 with `database_error`. A dry run against an older schema, where a table or a column is missing, fails the same way with a fix that says a dry run does not upgrade the schema, and a busy store or a broken file gets no such fix. A refusal prints the JSON failure envelope with exit status 3, 4, 5 or 6, as `speakers assign` describes, and its `command` reads `muesli-cli speakers clear`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1131: SpeakersClearCommand declares the command, its label and route options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 396: write decides whether the label changes and prints the assign that puts a cleared name back |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 116: clear removes the name of one label |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 776: clearSpeakerName removes the names, unconfirms the print and runs as one transaction |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-write-tests.swift` | Automated test | `SpeakerCLIWriteTests` checks that clear removes the name and stops the print teaching, that clearing an unnamed label changes nothing and that the printed undo of an assign returns the label to how it was, and "--remove-person keeps the note of a label change no command takes back, ahead of the removed-person note, in a dry run and a real one" |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-clear.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-assign.md](speakers-assign.md) - Names a label, the command this one undoes
- [speakers-rename.md](speakers-rename.md) - Changes the person on a named label
