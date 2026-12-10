---
title: "MUE-254 -- Undo a speaker review batch"
description: "This scenario checks Undo a speaker review batch for MUE-254: the dry run lists what the undo removes, the undo removes the batch with its rows and the meeting is offered to the next review again"
version: 1.0.0.0
---

# MUE-254 -- Undo a speaker review batch

---

## 1. OVERVIEW

This scenario checks that undoing a review batch removes its voice samples and its name rows, that its dry run changes nothing and that the meeting of the batch is offered to the next review again. It matters because this undo has no undo, so the dry run is the last look.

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

- Feature ID: MUE-254
- Feature Name: Undo a speaker review batch
- Scenario Objective: The dry run lists the rows it would remove and writes nothing, the undo removes the batch, the list no longer shows it and the next review counts the meeting again.
- Exact Prompt: `I want to take back one speaker review completely.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` and note the `batchID` of the first row.
3. Run `muesli-cli speakers review undo <batchID> --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers review undo <batchID> --db-path "$D" --support-dir "$S"`.
6. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers review run --dry-run --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers review undo <batchID> --dry-run --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `removedVoicePrints` is above 0 and `removedAssignments` is 1.
- Step 4: the batch of step 2 is still listed.
- Step 5: exit status 0 with the same counts and `dryRun` set to `false`.
- Step 6: the batch of step 2 is no longer listed.
- Step 7: `candidateCount` is 1.
- Step 8: exit status 3 and `error.code` is `not_found`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the undo removes the batch from the list and the meeting is a review candidate again.
- FAIL when the dry run removes the batch, the batch stays listed after the undo or the next review does not count the meeting.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. If step 7 counts 0 meetings, check that no other run left a voice sample on that meeting, then run [MUE-249](speakers-review-run.md) again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no review batch could be made in the lane.
- Undo: This undo has no undo. Make a new batch with [MUE-249](speakers-review-run.md) if you need one, and delete the fixture meetings in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-review-undo.md`](../../feature-catalog/command-line/speakers-review-undo.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-254
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-undo.md`
