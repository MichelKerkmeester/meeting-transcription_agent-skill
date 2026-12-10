---
title: "MUE-249 -- Run the older meetings speaker review"
description: "This scenario checks Run the older meetings speaker review for MUE-249: the dry run counts one older meeting, the run stores one suggestion and names nothing, with one progress line on stderr"
version: 1.0.0.0
---

# MUE-249 -- Run the older meetings speaker review

---

## 1. OVERVIEW

This scenario checks that the review run counts the older fixture meeting in a dry run, then listens to its recording, prints one progress line and stores a suggestion of `Captain Teasel` without naming anyone, and that its printed undo removes the batch. It matters because the review writes many rows at once and must leave every decision to a person.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, the fixture audio file, with part A and part B read by two different people, was imported once with **Remember voices** on, and the part A label of that meeting reads `Captain Teasel`, set with **Who is this…**.
- In the lane, the same file was then imported a second time with **Remember voices** off, so the second meeting holds no voice sample. **Remember voices** is on again now. Note your value first.
- The lane has opened once since it was installed, so the speaker model is on this Mac.
- No meeting records and no model download runs in the lane.

- Feature ID: MUE-249
- Feature Name: Run the older meetings speaker review
- Scenario Objective: The dry run counts one meeting and its audio and writes nothing, the run reviews that meeting with one progress line and stores one suggestion of `Captain Teasel`, no label is named, the printed undo removes the batch and a `--limit` of 0 is refused.
- Exact Prompt: `I want muesli to check my older meetings for speakers it already knows, from the command line, without naming anyone yet.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers review run --dry-run --db-path "$D" --support-dir "$S"`.
3. Run `muesli-cli speakers review list --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers review run --db-path "$D" --support-dir "$S"` and note `data.batchID` and `data.undo`.
5. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` with the `id` from `data.reviewedMeetings` of step 4.
6. Run the command from `data.undo` of step 4 as it was printed. It already carries `--db-path` and `--support-dir`.
7. Run `muesli-cli speakers review run --dry-run --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli speakers review run --limit 0 --dry-run --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0, `dryRun` is `true`, `candidateCount` and `selectedCount` are 1, `audioSeconds` is above 0, `speakerModelCached` is `true`, `batchID` and `undo` are `null` and `undoNote` reads `A dry run writes nothing, so there is nothing to undo.`
- Step 3: exit status 0 and `data` holds no row for the review of this run.
- Step 4: exit status 0, stderr shows one line `speakers review: meeting 1 of 1 (id <id>)`, `reviewedMeetings` holds that id, `batchID` starts with `review-`, `suggestions` holds one row with `name` `Captain Teasel` and `state` `suggested`, `undo` reads `muesli-cli speakers review undo <batchID>` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 5: one label carries a suggestion of `Captain Teasel` with the `batchID` of step 4, and no label of that meeting has a `name`.
- Step 6: exit status 0 and `removedVoicePrints` is above 0.
- Step 7: `candidateCount` is 1 again.
- Step 8: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers review run`, `error.code` is `invalid_input` and `error.message` reads `--limit must be 1 or more.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run counts one meeting and writes nothing, the run prints one progress line, stores a suggestion of `Captain Teasel` and names no label, the undo makes the meeting a candidate again and the `--limit` of 0 is refused with exit status 4.
- FAIL when the dry run stores a batch, the run names a label, prints more than the JSON envelope on stdout, stores no suggestion for the taught voice or the undo leaves the meeting out of the next count.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. If step 2 counts 0 meetings, the second import kept a voice sample: **Remember voices** was on at that import.
3. If step 4 fails with `not_found` about the speaker model, open the lane once so it downloads the model. `--allow-download` lets the command download it instead.
4. If step 4 stores no suggestion, check in the lane that the part A label of the first meeting still reads `Captain Teasel`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed, the fixture file holds one voice or the speaker model is missing.
- Undo: Run `muesli-cli speakers review undo <batchID> --db-path "$D" --support-dir "$S"` if a batch of this run is still listed by `speakers review list`. Set **Remember voices** back to your value and delete both fixture meetings in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-review-run.md`](../../feature-catalog/command-line/speakers-review-run.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-249
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-review-run.md`
