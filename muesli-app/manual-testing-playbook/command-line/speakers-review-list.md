---
title: "MUE-250 -- List speaker review batches"
description: "This scenario checks List speaker review batches for MUE-250: the batch of a command line review is listed first with its meeting and counts"
version: 1.0.0.0
---

# MUE-250 -- List speaker review batches

---

## 1. OVERVIEW

This scenario checks that the list command shows the review batch of the scratch library with its start time, its meeting and its counts. It matters because every review decision takes the batch id this list prints.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- In the lane, one review batch exists whose suggestions nobody decided: [MUE-249](speakers-review-run.md) up to its step 4 makes one. `muesli-cli speakers review list --db-path "$D" --support-dir "$S"` then lists it first.
- No meeting records and no model download runs in the lane.

- Feature ID: MUE-250
- Feature Name: List speaker review batches
- Scenario Objective: The batch is listed first with one meeting, voice prints above 0, one suggested row and no applied row.
- Exact Prompt: `I want to see the speaker reviews that ran on my older meetings and their ids.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0 and the first row of `data` carries a `batchID` that starts with `review-`, a `startedAt` time of today, one id in `meetingIDs`, `voicePrints` above 0, `suggested` set to 1 and `applied` set to 0.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the batch is the first row with one meeting, prints above 0 and one suggested row.
- FAIL when the command fails, the batch is missing or its counts differ.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Run `muesli-cli speakers review show <batchID> --db-path "$D" --support-dir "$S"` with the id that [MUE-249](speakers-review-run.md) printed and check that it is found.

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
| [`command-line/speakers-review-list.md`](../../feature-catalog/command-line/speakers-review-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-250
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-list.md`
