---
title: "MUE-246 -- Clear a speaker name"
description: "This scenario checks Clear a speaker name for MUE-246: the name of a label goes, its voice sample stops teaching, a second clear changes nothing and the printed undo names it again"
version: 1.0.0.0
---

# MUE-246 -- Clear a speaker name

---

## 1. OVERVIEW

This scenario checks that clear removes the name of a label, that the label's voice sample stops teaching, that clearing an unnamed label changes nothing and that the printed undo names the label again. It matters because clear is the undo of every assign and rename.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, **Remember voices** is on in **Settings** under **Meetings**, and it was on when the fixture meeting was imported.
- In the lane, the library holds one completed meeting imported from the fixture audio file with **Import**, then **Audio file…**. Part A and part B of that file are read by two different people, so its transcript shows **Speaker 1** and **Speaker 2**.
- `Captain Teasel` and `Doctor Bramble` are people of that meeting, added in the lane with the person control in the meeting header: **Add people**, then **Add person**, then **Enter a name…**.
- No meeting records and no model download runs in the lane.
- **Speaker 1** of the fixture meeting reads `Captain Teasel`. Set it in the lane with **Who is this…**.

- Feature ID: MUE-246
- Feature Name: Clear a speaker name
- Scenario Objective: The dry run predicts an empty label and writes nothing, the clear leaves **Speaker 1** without a name and an unconfirmed sample, a second clear changes nothing and the undo names it again.
- Exact Prompt: `I want to take a speaker name back from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers clear <id> --label "Speaker 1" --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers clear <id> --label "Speaker 1" --db-path "$D" --support-dir "$S"` and note `data.undo`.
6. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli speakers clear <id> --label "Speaker 1" --dry-run --db-path "$D" --support-dir "$S"`.
8. Run the command from `data.undo` of step 5 followed by `--db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `before.name` is `Captain Teasel` and `after` has no `state`.
- Step 4: `Speaker 1` still reads `Captain Teasel`.
- Step 5: exit status 0 and `undo` starts with `muesli-cli speakers assign <id> --label 'Speaker 1' --person`.
- Step 6: `Speaker 1` has no `name` and `voiceSampleConfirmed` is `false`.
- Step 7: exit status 0, `changed` is `false` and the payload has no `undo`.
- Step 8: exit status 0, `after.name` is `Captain Teasel` and `after.locked` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the clear removes the name and confirms no sample, the second clear changes nothing and the undo names **Speaker 1** again.
- FAIL when the dry run writes, the name or a confirmed sample stays after the clear, the second clear reports a change or the undo leaves the label empty.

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
