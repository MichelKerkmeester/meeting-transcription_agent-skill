---
title: "MUE-245 -- Rename a speaker label"
description: "This scenario checks Rename a speaker label for MUE-245: a named label moves to the other fixture person, an unnamed label is refused, the printed undo restores the first person, a --create dry run makes no person and --create with --remove-person is refused"
version: 1.0.0.0
---

# MUE-245 -- Rename a speaker label

---

## 1. OVERVIEW

This scenario checks that rename moves a named label to another person, that its dry run changes nothing, that an unnamed label is refused and that the printed undo puts the first person back. It also checks that a `--create` dry run makes no person and that `--create` with `--remove-person` is refused. It matters because a wrong name must be fixable without clearing it first.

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
- **Speaker 1** of the fixture meeting reads `Captain Teasel` and **Speaker 2** holds no name. Set them in the lane with **Who is this…** and **Clear name**.
- No person in the lane is called `Ada Synthetic`.

- Feature ID: MUE-245
- Feature Name: Rename a speaker label
- Scenario Objective: The dry run predicts `Doctor Bramble` and writes nothing, the write moves **Speaker 1** to `Doctor Bramble`, an unnamed label is refused and the undo restores `Captain Teasel`. A `--create` dry run predicts `Ada Synthetic` without making the person, and `--create` with `--remove-person` is refused.
- Exact Prompt: `I named the wrong person on a speaker and want to change it to the right one from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers rename <id> --label "Speaker 1" --person "Doctor Bramble" --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers rename <id> --label "Speaker 1" --person "Doctor Bramble" --db-path "$D" --support-dir "$S"` and note `data.undo`.
6. Run `muesli-cli speakers rename <id> --label "Speaker 2" --person "Captain Teasel" --dry-run --db-path "$D" --support-dir "$S"`.
7. Run the command from `data.undo` of step 5 as it was printed. It already carries `--db-path` and `--support-dir`.
8. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` and note the `personID` of `Speaker 1`.
9. Run `muesli-cli speakers rename <id> --label "Speaker 1" --person "Ada Synthetic" --create --dry-run --db-path "$D" --support-dir "$S"`.
10. Run `muesli-cli speakers people --query "Ada" --db-path "$D" --support-dir "$S"`.
11. Run `muesli-cli speakers rename <id> --label "Speaker 1" --person "Ada Synthetic" --create --remove-person "<personID from step 8>" --dry-run --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `before.name` is `Captain Teasel` and `after.name` is `Doctor Bramble`.
- Step 4: `Speaker 1` still reads `Captain Teasel`.
- Step 5: exit status 0, `after.name` is `Doctor Bramble`, `undo` starts with `muesli-cli speakers rename <id> --label 'Speaker 1' --person`, and after the person id it carries `--route` and the route of the label, then `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 6: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers rename`, `error.code` is `invalid_input` and the message says `Speaker 2` has no name to rename.
- Step 7: exit status 0 and `after.name` is `Captain Teasel`.
- Step 8: `Speaker 1` reads `Captain Teasel` and `Speaker 2` has no `name`.
- Step 9: exit status 0, `dryRun` is `true`, `changed` is `true`, `before.name` is `Captain Teasel`, `after.name` is `Ada Synthetic` and `after` has no `personID`, `createdPerson.personID` is `null`, `createdPerson.name` is `Ada Synthetic`, `undo` is `null` and `undoNote` starts with `A dry run prints no undo`.
- Step 10: exit status 0 and `data` holds no row for `Ada Synthetic`.
- Step 11: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers rename`, `error.code` is `invalid_input`, `error.message` reads `--remove-person cannot be combined with --create.` and `error.fix` reads `Make the two writes one after the other.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the rename moves **Speaker 1** to `Doctor Bramble`, the unnamed label is refused, the undo restores `Captain Teasel`, the `--create` dry run makes no person and `--create` with `--remove-person` is refused.
- FAIL when the dry run writes, the rename leaves `Captain Teasel`, the unnamed label is renamed or the undo does not restore the first person. Also FAIL when step 10 lists `Ada Synthetic` or step 11 exits 0.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` before step 3 and check that `Speaker 1` reads `Captain Teasel`, since a rename needs a name to replace.
3. Run `muesli-cli speakers --help`. When it does not list the speaker commands, the installed tool predates them.
4. When step 11 reads `--remove-person must be the id of the person Speaker 1 is named after.`, the id passed is not the `personID` of `Speaker 1` from step 8: copy it again.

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
| [`command-line/speakers-rename.md`](../../feature-catalog/command-line/speakers-rename.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-245
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-rename.md`
