---
title: "MUE-253 -- Reject a speaker review batch"
description: "This scenario checks Reject a speaker review batch for MUE-253: a dry run names what it would reject, the reject records the rejection and the review undo removes it"
version: 1.0.0.0
---

# MUE-253 -- Reject a speaker review batch

---

## 1. OVERVIEW

This scenario checks that rejecting a review batch removes its waiting suggestion and records that the label is not that person, that its dry run changes nothing and that undoing the review removes the rejection. It matters because a rejection stops the matcher proposing that person again.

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

- Feature ID: MUE-253
- Feature Name: Reject a speaker review batch
- Scenario Objective: The dry run reports one item it would reject and writes nothing, the reject lists `Captain Teasel` as rejected on the label, and the review undo removes that rejection.
- Exact Prompt: `I want to say no to everything one speaker review suggested.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` and note the `batchID` and the meeting id of the first row.
3. Run `muesli-cli speakers review reject <batchID> --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers review reject <batchID> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` with the meeting id from step 2.
6. Run `muesli-cli speakers review undo <batchID> --dry-run --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers review undo <batchID> --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is 1, the one item reads `would reject`, `undo` is `null` and `undoNote` reads `A dry run writes nothing, so there is nothing to undo.`
- Step 4: exit status 0, the one item reads `rejected` `undo` reads `muesli-cli speakers review undo <batchID>` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 5: the label of the batch has no suggestion and its `rejected` list holds `Captain Teasel`.
- Step 6: exit status 0, `dryRun` is `true` and `removedRejections` holds one row for that label and `Captain Teasel`.
- Step 7: exit status 0 and `removedRejections` holds the same row.
- Step 8: the `rejected` list of that label is empty.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the reject records `Captain Teasel` as rejected on the label and the review undo removes that rejection.
- FAIL when the dry run writes, the suggestion stays, no rejection is listed or the review undo leaves the rejection.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. If the item reads `skipped: the suggestion changed` or `skipped: the label was named meanwhile`, the label was decided or named in the lane between the steps, `changed` is 0, and `undo` is `null` with the `undoNote` `Nothing changed, so there is nothing to undo.` Make a fresh batch with [MUE-249](speakers-review-run.md).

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
| [`command-line/speakers-review-reject.md`](../../feature-catalog/command-line/speakers-review-reject.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-253
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-reject.md`
