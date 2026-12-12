---
title: "MUE-264 -- Remove an unused person"
description: "This scenario checks Remove an unused person for MUE-264 on a copy of a scratch library: a dry run predicts the removal and leaves the copy byte for byte, a person still in a meeting's people is refused with the kind and the meeting, and the real run removes the unused person"
version: 1.0.0.0
---

# MUE-264 -- Remove an unused person

---

## 1. OVERVIEW

This scenario checks that a dry run of remove-person predicts the removal of a person nothing refers to and leaves the database byte for byte, that a person still in a meeting's people is refused with the kind of use and the meeting, and that the real run removes the unused person. It matters because a removed person has no undo, so the refusal and the dry run are what keep a person in use safe.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a copy of a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In the lane, the library holds one completed meeting imported from the fixture audio file: press Command-K and choose **Import audio file…**.
- `Captain Teasel` is a person of that meeting, added in the lane with the people popover of the meeting page: **Edit people…** (Shift-Command-P), then **Add person**, then **Enter a name…**. No other person in the lane is called `Captain Teasel`.
- `Ada Synthetic` was added to that meeting the same way and then removed from it with the remove button in its **People** row, so she is a person of the library with no place in any meeting.
- No meeting records and no model download runs in the lane. Quit the lane app before the copy is made, so the copy holds every write.
- In one Terminal window, `D` holds the path of the lane's library file. Type `D=`, drag the library file of the lane folder, the file whose name ends in `.db` and that is not a backup, and press Return. Then run `T=$(mktemp -d)`, then `for f in "$D" "$D-wal" "$D-shm"; do [ -e "$f" ] && cp "$f" "$T/"; done` and then `C="$T/$(basename "$D")"`. `C` is the copy. Every `muesli-cli` step carries `--db-path "$C" --support-dir "$T"`, and no step runs without them, so no step reads or writes the lane's own library.
- `muesli-cli speakers --help` lists `remove-person`, so the installed tool has the command.
- The real removal runs only after the dry run printed what this scenario expects.

- Feature ID: MUE-264
- Feature Name: Remove an unused person
- Scenario Objective: The dry run predicts removing `Ada Synthetic` with one typed-name identifier and leaves the copy byte for byte, `Captain Teasel` is refused with `meetingPeople` and the meeting id and nothing is written, and the real run removes `Ada Synthetic`, after which the name finds nobody.
- Exact Prompt: `I want to delete a person that is left over in my library from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$C" --support-dir "$T"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$C" --support-dir "$T"` and note the `id` of the only row.
3. Run `muesli-cli speakers people --query "Ada" --db-path "$C" --support-dir "$T"`.
4. Run `shasum "$C"` and note the checksum.
5. Run `muesli-cli speakers remove-person "Ada Synthetic" --dry-run --db-path "$C" --support-dir "$T"`.
6. Run `shasum "$C"` again.
7. Run `muesli-cli speakers remove-person "Captain Teasel" --db-path "$C" --support-dir "$T"`.
8. Run `shasum "$C"` again.
9. Run `muesli-cli speakers remove-person "Ada Synthetic" --db-path "$C" --support-dir "$T"`.
10. Run `muesli-cli speakers remove-person "Ada Synthetic" --dry-run --db-path "$C" --support-dir "$T"`.
11. Run `muesli-cli speakers people --query "Capt" --db-path "$C" --support-dir "$T"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `databasePath` is the path of `C`. Stop here if it names the folder of your own Muesli or the lane folder.
- Step 3: exit status 0 and `data` is empty, because `speakers people` lists only people with a place in a meeting.
- Step 5: exit status 0, `ok` is `true`, `action` is `remove-person`, `dryRun` is `true`, `changed` is `true`, `removedPerson.name` is `Ada Synthetic` with a `personID` that starts with `person:`, `nameIsIdentifier` is `false`, `identifiersRemoved` holds one row with `kind` `typedName` and `count` 1, `undo` is `null` and `undoNote` starts with `No command brings back a removed person`.
- Step 6: the checksum equals the one of step 4.
- Step 7: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers remove-person`, `error.code` is `invalid_input` and `error.message` starts with `Person person:` and holds `is still in use, so nothing was removed:` and `meetingPeople`, followed by the meeting id of step 2 in brackets. The fix starts with `Remove them from the people of meeting` and the same id. Nothing the command printed holds `Captain Teasel`.
- Step 8: the checksum equals the one of step 4.
- Step 9: exit status 0, `dryRun` is `false`, `removedPerson` and `identifiersRemoved` read as in step 5 and `undo` is `null`.
- Step 10: exit status 3, `error.code` is `not_found` and `error.message` reads `No person is called "Ada Synthetic".`
- Step 11: exit status 0 and `data` still holds the `Captain Teasel` row.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run predicts the removal of `Ada Synthetic` and leaves the copy unchanged, `Captain Teasel` is refused with `meetingPeople` and the meeting id and the copy stays unchanged, and the real run removes `Ada Synthetic` so that her name then finds nobody.
- FAIL when the dry run changes the checksum, the refusal exits 0, writes, prints the stored name or names no meeting, step 9 exits other than 0, or step 10 still finds `Ada Synthetic`. Also FAIL when step 11 no longer lists `Captain Teasel`.

### Failure Triage

1. Run step 1 again. If `databasePath` is not the path of `C`, the variables point at the wrong file: set `C` and `T` again before any other step.
2. When step 5 exits 4 and names `meetingPeople`, `Ada Synthetic` is still in the meeting's people. Remove her in the lane, quit it and make the copy again.
3. When step 5 exits 4 with `More than one person is called`, an earlier run left a second `Ada Synthetic`. Pass the id the message lists for the one with no place in a meeting.
4. Run `muesli-cli speakers --help`. When it does not list `remove-person`, the installed tool predates it.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool has no `remove-person`.
- Undo: run `rm -r "$T"` to delete the copy. The lane's own library was never written. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-remove-person.md`](../../feature-catalog/command-line/speakers-remove-person.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-264
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-remove-person.md`
