---
title: "MUE-246 -- Clear a speaker name"
description: "This scenario checks Clear a speaker name for MUE-246: the name of a label goes, its voice sample stops teaching, a second clear changes nothing, the printed undo names it again and a --remove-person dry run predicts the removal while a wrong id is refused"
version: 1.0.0.0
---

# MUE-246 -- Clear a speaker name

---

## 1. OVERVIEW

This scenario checks that clear removes the name of a label, that the label's voice sample stops teaching, that clearing an unnamed label changes nothing and that the printed undo names the label again. It also checks that a `--remove-person` dry run predicts the removal without removing anyone and that an id other than the label's person is refused. It matters because clear is the printed undo of an assign on a label that held nothing else, and with `--remove-person` the undo of an `assign --create`.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, **Remember voices** is on in **Settings** under **Meetings**, and it was on when the fixture meeting was imported.
- In the lane, the library holds one completed meeting imported from the fixture audio file: press Command-K and choose **Import audio file…**. Part A and part B of that file are read by two different people, so its transcript shows **Speaker 1** and **Speaker 2**.
- `Captain Teasel` and `Doctor Bramble` are people of that meeting, added in the lane with the people popover of the meeting page: **Edit people…** (Shift-Command-P), then **Add person**, then **Enter a name…**.
- No meeting records and no model download runs in the lane.
- **Speaker 1** of the fixture meeting reads `Captain Teasel`. Set it in the lane with **Who is this…**.

- Feature ID: MUE-246
- Feature Name: Clear a speaker name
- Scenario Objective: The dry run predicts an empty label and writes nothing, the clear leaves **Speaker 1** without a name and an unconfirmed sample, a second clear changes nothing and the undo names it again. A `--remove-person` dry run predicts removing `Captain Teasel` with a warning and keeps the person, and a `--remove-person` id that is not the label's person is refused.
- Exact Prompt: `I want to take a speaker name back from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers clear <id> --label "Speaker 1" --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers clear <id> --label "Speaker 1" --db-path "$D" --support-dir "$S"` and note `data.undo`.
6. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers clear <id> --label "Speaker 1" --dry-run --db-path "$D" --support-dir "$S"`.
8. Run the command from `data.undo` of step 5 as it was printed. It already carries `--db-path` and `--support-dir`. Note `data.after.personID`.
9. Run `muesli-cli speakers clear <id> --label "Speaker 1" --remove-person "<after.personID from step 8>" --dry-run --db-path "$D" --support-dir "$S"`.
10. Run `muesli-cli speakers clear <id> --label "Speaker 1" --remove-person "synthetic-person" --dry-run --db-path "$D" --support-dir "$S"`.
11. Run `muesli-cli speakers people --query "Capt" --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `before.name` is `Captain Teasel` and `after` has no `state`.
- Step 4: `Speaker 1` still reads `Captain Teasel`.
- Step 5: exit status 0, `undo` starts with `muesli-cli speakers assign <id> --label 'Speaker 1' --person`, and after the person id it carries `--route` and the route of the label, then `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 6: `Speaker 1` has no `name` and `voiceSampleConfirmed` is `false`.
- Step 7: exit status 0, `changed` is `false`, `after` equals `before`, and `undo` and `undoNote` are both `null`.
- Step 8: exit status 0, `after.name` is `Captain Teasel` and `after.locked` is `true`.
- Step 9: exit status 0, `dryRun` is `true`, `removedPerson.personID` is the id from step 8, `removedPerson.name` is `Captain Teasel`, `createdPerson` is `null`, `undo` is `null`, `undoNote` holds `No command brings back a removed person`, after the label change's own note when that change has no exact undo, and ends with `makes a new person with another id.`, and `meta.warnings` holds a line that starts with `A dry run does not check whether anything else uses the person` and ends with `still changes the label and prints the undo of that label change.`
- Step 10: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers clear`, `error.code` is `invalid_input` and `error.message` reads `--remove-person must be the id of the person Speaker 1 is named after.` Nothing the command printed holds `synthetic-person`.
- Step 11: exit status 0 and `data` still holds the `Captain Teasel` row.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the clear removes the name and confirms no sample, the second clear changes nothing, the undo names **Speaker 1** again, the `--remove-person` dry run predicts the removal and keeps the person, and the wrong id is refused.
- FAIL when the dry run writes, the name or a confirmed sample stays after the clear, the second clear reports a change or the undo leaves the label empty. Also FAIL when step 11 no longer lists `Captain Teasel` or step 10 exits 0 or prints the id it was given.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` before step 3 and check that `Speaker 1` reads `Captain Teasel`.
3. Run `muesli-cli speakers --help`. When it does not list the speaker commands, the installed tool predates them.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the fixture file holds one voice.
- Undo: Run `muesli-cli speakers clear <id> --label "Speaker 1" --db-path "$D" --support-dir "$S"` if you want **Speaker 1** without a name again. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-clear.md`](../../feature-catalog/command-line/speakers-clear.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-246
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-clear.md`
