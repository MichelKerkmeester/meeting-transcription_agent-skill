---
title: "MUE-244 -- Name a speaker label"
description: "This scenario checks Name a speaker label for MUE-244: a dry run predicts the name, the write names the label in the open lane app and the printed undo clears it"
version: 1.0.0.0
---

# MUE-244 -- Name a speaker label

---

## 1. OVERVIEW

This scenario checks that assign names an unnamed label of the fixture meeting, that its dry run changes nothing, that the lane app shows the name without a reload and that the printed undo takes the name back. It matters because the command writes while the app runs, so the app must follow it.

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
- **Speaker 1** of the fixture meeting holds no name. In the lane, click it, then **Clear name**, if it reads a name.
- The fixture meeting is open in the lane app with **Transcript** selected.

- Feature ID: MUE-244
- Feature Name: Name a speaker label
- Scenario Objective: The dry run predicts `Captain Teasel` and writes nothing, the write names **Speaker 1** in the open lane app, a second assign is refused and the printed undo clears the name.
- Exact Prompt: `I want to name the first speaker of a meeting from the command line and see the name in the app at once.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Captain Teasel" --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Captain Teasel" --db-path "$D" --support-dir "$S"` and note `data.undo`.
6. Look at the open transcript in the lane app without clicking anything.
7. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Doctor Bramble" --dry-run --db-path "$D" --support-dir "$S"`.
8. Run the command from `data.undo` of step 5 followed by `--db-path "$D" --support-dir "$S"`.
9. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `before` has no `state`, `after.name` is `Captain Teasel`, `after.locked` is `true` and `after.source` is `user`.
- Step 4: `Speaker 1` still has no `name`.
- Step 5: exit status 0, `dryRun` is `false`, `after.state` is `applied` and `undo` reads `muesli-cli speakers clear <id> --label 'Speaker 1'`.
- Step 6: within a few seconds the **Speaker 1** lines read `Captain Teasel`.
- Step 7: exit status 4, `error.code` is `invalid_input` and the message says `Speaker 1` is already named.
- Step 8: exit status 0 and `after` has no `state`.
- Step 9: `Speaker 1` has no `name` and `voiceSampleConfirmed` is `false`. The lane app shows **Speaker 1** again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the write shows `Captain Teasel` in the open lane app without a reload, the second assign is refused and the undo leaves **Speaker 1** without a name.
- FAIL when the dry run writes, the lane app keeps **Speaker 1** after the write until you reopen the meeting, the second assign succeeds or the undo leaves the name.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Run `muesli-cli speakers people --query Capt --db-path "$D" --support-dir "$S"` and pass the `personID` with `--person` if the name is not found.
3. Reopen the meeting in the lane. When the name shows only then, the lane app lacks the relay of the command line notice.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the fixture file holds one voice.
- Undo: Run `muesli-cli speakers clear <id> --label "Speaker 1" --db-path "$D" --support-dir "$S"` if **Speaker 1** still reads a name. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-assign.md`](../../feature-catalog/command-line/speakers-assign.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-244
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-assign.md`
