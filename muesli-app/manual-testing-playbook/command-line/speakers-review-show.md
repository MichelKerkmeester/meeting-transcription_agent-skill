---
title: "MUE-251 -- Show a speaker review batch"
description: "This scenario checks Show a speaker review batch for MUE-251: the suggestion of the batch is listed with its meeting, label, person and confidence, and an unknown batch is refused"
version: 1.0.0.0
---

# MUE-251 -- Show a speaker review batch

---

## 1. OVERVIEW

This scenario checks that the show command lists the suggestion of one review batch with its meeting, label, person, state and confidence, and refuses an unknown batch id. It matters because the operator reads this list before saying yes to a batch.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- In the lane, one review batch exists whose suggestions nobody decided: [MUE-249](speakers-review-run.md) up to its step 4 makes one. `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` then lists it first.
- No meeting records and no model download runs in the lane.

- Feature ID: MUE-251
- Feature Name: Show a speaker review batch
- Scenario Objective: The batch lists one suggested row of `Captain Teasel` with a confidence word, and an unknown id fails with `not_found`.
- Exact Prompt: `I want to see what one speaker review suggested before I decide on it.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` and note the `batchID` of the first row.
3. Run `muesli-cli speakers review show <batchID> --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers review show no-such-batch --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0 and the first row holds one meeting id.
- Step 3: exit status 0, `rows` holds one row with that meeting id, a numbered `label`, `state` `suggested`, `name` `Captain Teasel`, a `score` and a `confidence` of `high`, `medium` or `low`.
- Step 4: exit status 3, `error.code` is `not_found` and `error.message` reads `No review batch has the id no-such-batch.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the batch lists its one suggestion with a confidence word and the unknown id is refused.
- FAIL when the suggestion is missing, a row carries a vector, an address or a path, or the unknown id returns rows.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Check that step 3 uses the `batchID` from step 2 exactly, since ids are long.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no review batch could be made in the lane.
- Undo: Nothing to undo, because the command writes nothing. Run `muesli-cli speakers review undo <batchID> --db-path "$D" --support-dir "$S"` when your run is over, and delete the fixture meetings in the lane.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-review-show.md`](../../feature-catalog/command-line/speakers-review-show.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-251
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-show.md`
