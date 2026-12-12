---
title: "MUE-243 -- Show the speakers of a meeting"
description: "This scenario checks Show the speakers of a meeting for MUE-243: the speaker labels of the fixture meeting come back with their line counts and an unknown meeting is refused"
version: 1.0.0.0
---

# MUE-243 -- Show the speakers of a meeting

---

## 1. OVERVIEW

This scenario checks that the show command lists the speaker labels of one fixture meeting with their line counts and their voice state, and refuses an unknown meeting. It matters because every speaker write starts from what this command prints.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- In the lane, **Remember voices** is on in **Settings** under **Meetings**, and it was on when the fixture meeting was imported.
- In the lane, the library holds one completed meeting imported from the fixture audio file: press Command-K and choose **Import audio file…**. Part A and part B of that file are read by two different people, so its transcript shows **Speaker 1** and **Speaker 2**.
- `Captain Teasel` and `Doctor Bramble` are people of that meeting, added in the lane with the people popover of the meeting page: **Edit people…** (Shift-Command-P), then **Add person**, then **Enter a name…**.
- No meeting records and no model download runs in the lane.
- No label of the fixture meeting holds a name. In the lane, click a named label, then **Clear name**, if one does.

- Feature ID: MUE-243
- Feature Name: Show the speakers of a meeting
- Scenario Objective: The fixture meeting lists **Speaker 1** and **Speaker 2** with line counts and no name, the unknown meeting fails with `not_found`, and a missing library and a call without a meeting ID each print a failure envelope with their own exit status.
- Exact Prompt: `I want to see who speaks in one meeting and which speakers still have no name.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` with the `id` from step 2.
4. Run `muesli-cli speakers show 999999 --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers show 1 --db-path "$S/no-such-library.db" --support-dir "$S"`.
6. Run `muesli-cli speakers show --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0 and the only row is the fixture meeting.
- Step 3: exit status 0, `data.meetingID` is the `id` from step 2 and `data.labels` lists `Speaker 1` before `Speaker 2`, each with a `lineCount` above 0, `hasVoiceprint` set to `true`, `locked` set to `false` and no `name`. No value is a list of numbers, an address or a file path.
- Step 4: exit status 3, `ok` is `false`, `command` reads `muesli-cli speakers show`, `error.code` is `not_found` and `error.message` reads `No meeting exists with id 999999.`
- Step 5: exit status 5, `ok` is `false`, `command` reads `muesli-cli speakers show` and `error.code` is `database_unavailable`. No file named `no-such-library.db` appears in the lane folder.
- Step 6: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers show`, `error.code` is `invalid_input` and `error.fix` reads ``Run `muesli-cli spec` for valid usage.``

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both labels show with a line count and no name, the unknown meeting fails with `not_found`, and the missing library and the missing meeting ID each print a failure envelope with exit status 5 and 4.
- FAIL when a label is missing, a label carries a name, the output holds a vector, an address or a path, the unknown meeting returns data, or a refusal exits 1 or prints no JSON envelope.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Open the fixture meeting in the lane and click **Transcript**. With one reader the transcript has no numbered labels and the list is empty.
3. Check **Remember voices** in the lane. With it off at the import, `hasVoiceprint` reads `false`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the fixture file holds one voice.
- Undo: Nothing to undo, because the command writes nothing. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-show.md`](../../feature-catalog/command-line/speakers-show.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-243
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-show.md`
