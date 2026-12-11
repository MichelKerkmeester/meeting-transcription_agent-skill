---
title: "MUE-248 -- Reject a speaker suggestion"
description: "This scenario checks Reject a speaker suggestion for MUE-248: the waiting suggestion on one label goes and stays rejected, and an assign to the same person names the label and clears the rejection"
version: 1.0.0.0
---

# MUE-248 -- Reject a speaker suggestion

---

## 1. OVERVIEW

This scenario checks that reject removes the suggestion of one label and records that the label is not that person, that its dry run changes nothing and that the printed undo, an assign, names the label and clears the rejection. It matters because reject has no undo command of its own.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, **Remember voices** is on and **Name speakers automatically** is off in **Settings** under **Meetings**. Note your values first.
- In the lane, the fixture audio file, with part A and part B read by two different people, was imported twice: press Command-K and choose **Import audio file…** each time. In the first meeting the part A label was named `Captain Teasel` and the part B label `Doctor Bramble` with **Who is this…**, before the second import.
- The second meeting shows a suggestion chip that names `Captain Teasel` above its transcript, and you did not click it.
- No meeting records and no model download runs in the lane.

- Feature ID: MUE-248
- Feature Name: Reject a speaker suggestion
- Scenario Objective: The dry run changes nothing, the reject removes the suggestion, lists `Captain Teasel` as rejected and prints no undo, and an assign to the same person names the label and clears the rejection.
- Exact Prompt: `I want to tell muesli that a suggested speaker is not that person, from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row, the second import.
3. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` and note the `label` whose `suggestions` name `Captain Teasel`.
4. Run `muesli-cli speakers reject <id> --label "<label>" --dry-run --db-path "$D" --support-dir "$S"` with that label.
5. Run `muesli-cli speakers reject <id> --label "<label>" --db-path "$D" --support-dir "$S"`.
6. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers assign <id> --label "<label>" --person "Captain Teasel" --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: that label has one suggestion with `name` `Captain Teasel`.
- Step 4: exit status 0, `dryRun` is `true`, `before.state` is `suggested` and `after` has no `state`.
- Step 5: exit status 0, `undo` is `null` and `undoNote` reads `No command removes a rejection once it is recorded or restores the suggestion it retracted.`
- Step 6: the label has no `name`, its `suggestions` are empty and its `rejected` list holds `Captain Teasel`.
- Step 7: exit status 0, `after.name` is `Captain Teasel` and `after.locked` is `true`.
- Step 8: the label reads `Captain Teasel` and its `rejected` list is empty.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the reject removes the suggestion, records `Captain Teasel` as rejected and prints a null `undo` with its `undoNote`, and the assign names the label and empties the rejected list.
- FAIL when the dry run writes, the suggestion stays after the reject, no rejection is listed, the reject prints an `undo` command or the assign leaves the rejection in place.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Open the second meeting in the lane. Without a chip above its transcript there is no suggestion to reject, so check that **Name speakers automatically** was off before the second import.
3. Run `muesli-cli speakers --help`. When it does not list the speaker commands, the installed tool predates them.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the second import shows no suggestion chip.
- Undo: Run `muesli-cli speakers clear <id> --label "<label>" --db-path "$D" --support-dir "$S"` to take the name of step 7 back. Set **Name speakers automatically** back to your value and delete both fixture meetings in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-reject.md`](../../feature-catalog/command-line/speakers-reject.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-248
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-reject.md`
