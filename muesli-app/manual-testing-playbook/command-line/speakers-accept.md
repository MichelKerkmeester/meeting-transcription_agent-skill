---
title: "MUE-247 -- Accept a speaker suggestion"
description: "This scenario checks Accept a speaker suggestion for MUE-247: the waiting suggestion on one label becomes a locked user name and a second accept changes nothing"
version: 1.0.0.0
---

# MUE-247 -- Accept a speaker suggestion

---

## 1. OVERVIEW

This scenario checks that accept turns the waiting suggestion of one label into a locked user name, that its dry run changes nothing and that a second accept reports no change. It matters because it is the command line form of the checkmark on a suggestion chip.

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

- Feature ID: MUE-247
- Feature Name: Accept a speaker suggestion
- Scenario Objective: The dry run predicts `Captain Teasel` and writes nothing, an accept on another route is refused, the accept makes a locked user name of the suggestion and prints no undo, and a second accept changes nothing.
- Exact Prompt: `I want to accept the name muesli suggests for one speaker from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row, the second import.
3. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` and note the `label` whose `suggestions` name `Captain Teasel` and the `route` of that label.
4. Run `muesli-cli speakers accept <id> --label "<label>" --dry-run --db-path "$D" --support-dir "$S"` with that label.
5. Run `muesli-cli speakers accept <id> --label "<label>" --route microphone --dry-run --db-path "$D" --support-dir "$S"`, or with `--route system` when the route of step 3 is `microphone`.
6. Run `muesli-cli speakers accept <id> --label "<label>" --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers accept <id> --label "<label>" --person "Captain Teasel" --dry-run --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: that label has one suggestion with `name` `Captain Teasel`, a `score`, a `confidence` of `high`, `medium` or `low` and no `name` of its own.
- Step 4: exit status 0, `dryRun` is `true`, `before.state` is `suggested` and `after.name` is `Captain Teasel` with `after.locked` set to `true`.
- Step 5: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers accept`, `error.code` is `invalid_input` and the message says the suggestion is on the route of step 3.
- Step 6: exit status 0, `after.state` is `applied`, `after.source` is `user`, `undo` is `null` and `undoNote` says that no command restores a suggestion and names `muesli-cli speakers review run`.
- Step 7: exit status 0, `changed` is `false`, `after` equals `before`, and `undo` and `undoNote` are both `null`.
- Step 8: the label reads `Captain Teasel` with `source` `user` and `locked` `true`, and its `suggestions` are empty.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the accept on another route is refused, the accept makes a locked user name of `Captain Teasel` with a null `undo` and its `undoNote`, and the second accept reports no change.
- FAIL when the dry run writes, the accept on another route succeeds, the label keeps its suggestion after the accept, the name is not locked, the accept prints an `undo` command or the second accept reports a change.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Open the second meeting in the lane. Without a chip above its transcript there is no suggestion to accept, so check that **Name speakers automatically** was off before the second import.
3. If step 4 says the label has several suggestions, pass `--person` with the id from step 3.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the second import shows no suggestion chip.
- Undo: Run `muesli-cli speakers clear <id> --label "<label>" --db-path "$D" --support-dir "$S"` to take the name of step 6 back. The suggestion does not come back. Set **Name speakers automatically** back to your value and delete both fixture meetings in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-accept.md`](../../feature-catalog/command-line/speakers-accept.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-247
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-accept.md`
