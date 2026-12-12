---
title: "MUE-242 -- List people for speaker naming"
description: "This scenario checks List people for speaker naming for MUE-242: the people of the scratch library come back with their id and sample count, a query narrows them and a bad limit is refused"
version: 1.0.0.0
---

# MUE-242 -- List people for speaker naming

---

## 1. OVERVIEW

This scenario checks that the people command lists the fixture people with their id, their name and their voice sample count, that a query narrows the list and that a limit outside 1 to 100 is refused. It matters because every speaker write takes the person id this command prints.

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

- Feature ID: MUE-242
- Feature Name: List people for speaker naming
- Scenario Objective: The two fixture people are listed with an id and a sample count, the query keeps one of them and the limit 0 is refused.
- Exact Prompt: `I want to see which people I can put on a speaker, with the id the command line needs.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli speakers people --db-path "$D" --support-dir "$S"`.
3. Run `muesli-cli speakers people --query Capt --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers people --limit 0 --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0 and `data` holds a row for `Captain Teasel` and one for `Doctor Bramble`, each with `personID`, `displayName`, `identifierOnly` set to `false` and `voiceSamples`.
- Step 3: exit status 0 and `data` holds the `Captain Teasel` row alone.
- Step 4: exit status 4, `ok` is `false`, `error.code` is `invalid_input` and `error.message` reads `--limit must be between 1 and 100.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both fixture people are listed with an id and a sample count, the query keeps `Captain Teasel` alone and the limit 0 fails with `invalid_input`.
- FAIL when a fixture person is missing, a row prints an address or a vector, the query returns both people or the limit 0 returns rows.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Open the fixture meeting in the lane and check that both names are people of that meeting. The command lists only the people of a meeting that is not deleted.
3. Run `muesli-cli speakers --help`. When it does not list the speaker commands, the installed tool predates them.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or holds no fixture meeting.
- Undo: Nothing to undo, because the command writes nothing. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/speakers-people.md`](../../feature-catalog/command-line/speakers-people.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-242
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/speakers-people.md`
