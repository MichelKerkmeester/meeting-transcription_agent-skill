---
title: "MUE-252 -- Accept a speaker review batch"
description: "This scenario checks Accept a speaker review batch for MUE-252: a dry run names what it would accept, the accept names the label and keeps the batch id, and the review undo takes the name back"
version: 1.0.0.0
---

# MUE-252 -- Accept a speaker review batch

---

## 1. OVERVIEW

This scenario checks that accepting a review batch turns its waiting suggestion into a locked user name that keeps the batch id, that its dry run changes nothing and that undoing the review removes the accepted name too. It matters because one command decides every suggestion of a batch.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, one review batch exists whose suggestions nobody decided: [MUE-249](speakers-review-run.md) up to its step 4 makes one. `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` then lists it first.
- No meeting records and no model download runs in the lane.

- Feature ID: MUE-252
- Feature Name: Accept a speaker review batch
- Scenario Objective: The dry run reports one item it would accept and writes nothing, the accept names the label `Captain Teasel` and the batch then counts one applied row, and the review undo removes that name.
- Exact Prompt: `I want to accept everything one speaker review suggested.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` and note the `batchID` and the meeting id of the first row.
3. Run `muesli-cli speakers review accept <batchID> --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers review accept <batchID> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"`.
6. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` with the meeting id from step 2.
7. Run `muesli-cli speakers review undo <batchID> --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is 1, the one item reads `would accept`, `undo` is `null` and `undoNote` reads `A dry run writes nothing, so there is nothing to undo.`
- Step 4: exit status 0, the one item reads `accepted` `undo` reads `muesli-cli speakers review undo <batchID>` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 5: the batch shows `suggested` 0 and `applied` 1.
- Step 6: one label reads `Captain Teasel` with `source` `user` and `locked` `true`.
- Step 7: exit status 0 and `removedAssignments` is 1.
- Step 8: no label of that meeting has a `name`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the accept names the label and the batch counts it as applied, and the review undo removes the name.
- FAIL when the dry run writes, the item reads anything but `accepted`, the batch loses the accepted row or the review undo leaves the name.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. If the item reads `skipped: the suggestion changed`, `skipped: the label was named meanwhile` or `skipped: already named`, the label was decided or named in the lane between the steps, `changed` is 0, and `undo` is `null` with the `undoNote` `Nothing changed, so there is nothing to undo.` Make a fresh batch with [MUE-249](speakers-review-run.md).

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no review batch could be made in the lane.
- Undo: Step 7 undoes the review. Delete the fixture meetings in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-review-accept.md`](../../feature-catalog/command-line/speakers-review-accept.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-252
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-accept.md`
