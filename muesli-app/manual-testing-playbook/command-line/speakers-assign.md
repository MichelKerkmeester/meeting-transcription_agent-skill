---
title: "MUE-244 -- Name a speaker label"
description: "This scenario checks Name a speaker label for MUE-244: a dry run predicts the name, the write names the label in the open lane app, the printed undo clears it, and --create adds a new person whose printed undo clears the label and keeps the person while something else uses them, and removes them once nothing does"
version: 1.0.0.0
---

# MUE-244 -- Name a speaker label

---

## 1. OVERVIEW

This scenario checks that assign names an unnamed label of the fixture meeting, that its dry run changes nothing, that the lane app shows the name without a reload and that the printed undo takes the name back. It also checks that `--create` adds a person for a name nobody has, writes nothing in a dry run, reuses that person afterwards and refuses an address, and that its printed undo clears the label and keeps the person while another label uses them, and removes the person once nothing else does. It also checks that `--create` refuses an id that names nobody. It matters because the command writes while the app runs, so the app must follow it, and because `--create` and `--remove-person` add and delete people.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli speakers --help` lists `people`, `show`, `assign` and `review`, so the installed tool has the speaker commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane, **Remember voices** is on in **Settings** under **Meetings**, and it was on when the fixture meeting was imported.
- In the lane, the library holds one completed meeting imported from the fixture audio file: press Command-K and choose **Import audio file…**. Part A and part B of that file are read by two different people, so its transcript shows **Speaker 1** and **Speaker 2**.
- `Captain Teasel` and `Doctor Bramble` are people of that meeting, added in the lane with the people popover of the meeting page: **Edit people…** (Shift-Command-P), then **Add person**, then **Enter a name…**.
- No meeting records and no model download runs in the lane.
- **Speaker 1** and **Speaker 2** of the fixture meeting hold no name. In the lane, click each, then **Clear name**, if it reads a name.
- No person in the lane is called `Ada Synthetic`.
- The fixture meeting is open in the lane app with **Transcript** selected.

- Feature ID: MUE-244
- Feature Name: Name a speaker label
- Scenario Objective: The dry run predicts `Captain Teasel` and writes nothing, the write names **Speaker 1** in the open lane app, a second assign is refused, the printed undo clears the name and an unknown address is refused without being printed back. Then `--create` makes `Ada Synthetic` only in the real run, a second `--create` reuses that person, the printed undo clears **Speaker 1** but keeps the person with a warning while **Speaker 2** still uses them, and removes the person once nothing does. Then `--create` with that deleted id is not found, and an address with `--create` is refused without being printed back.
- Exact Prompt: `I want to name the first speaker of a meeting from the command line and see the name in the app at once.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Captain Teasel" --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
5. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Captain Teasel" --db-path "$D" --support-dir "$S"` and note `data.undo`.
6. Look at the open transcript in the lane app without clicking anything.
7. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Doctor Bramble" --dry-run --db-path "$D" --support-dir "$S"`.
8. Run the command from `data.undo` of step 5 as it was printed. It already carries `--db-path` and `--support-dir`.
9. Run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"`.
10. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "synthetic@invalid" --dry-run --db-path "$D" --support-dir "$S"`.
11. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Ada Synthetic" --create --dry-run --db-path "$D" --support-dir "$S"`.
12. Run `muesli-cli speakers people --query "Ada" --db-path "$D" --support-dir "$S"`.
13. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "Ada Synthetic" --create --db-path "$D" --support-dir "$S"` and note `data.undo` and `data.createdPerson.personID`.
14. Look at the open transcript in the lane app without clicking anything.
15. Run `muesli-cli speakers assign <id> --label "Speaker 2" --person "Ada Synthetic" --create --dry-run --db-path "$D" --support-dir "$S"`.
16. Run `muesli-cli speakers assign <id> --label "Speaker 2" --person "Ada Synthetic" --create --db-path "$D" --support-dir "$S"`.
17. Run the command from `data.undo` of step 13 as it was printed, and note the whole JSON envelope, `meta` included.
18. Run `muesli-cli speakers people --query "Ada" --db-path "$D" --support-dir "$S"`.
19. Run `muesli-cli speakers clear <id> --label "Speaker 2" --dry-run --db-path "$D" --support-dir "$S"`.
20. Run `muesli-cli speakers clear <id> --label "Speaker 2" --db-path "$D" --support-dir "$S"`.
21. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "<createdPerson.personID from step 13>" --db-path "$D" --support-dir "$S"`.
22. Run the command from `data.undo` of step 13 again, as it was printed.
23. Run `muesli-cli speakers people --query "Ada" --db-path "$D" --support-dir "$S"`.
24. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "<createdPerson.personID from step 13>" --create --dry-run --db-path "$D" --support-dir "$S"`.
25. Run `muesli-cli speakers assign <id> --label "Speaker 1" --person "synthetic@invalid" --create --dry-run --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `before` has no `state`, `after.name` is `Captain Teasel`, `after.locked` is `true` and `after.source` is `user`.
- Step 4: `Speaker 1` still has no `name`.
- Step 5: exit status 0, `dryRun` is `false`, `after.state` is `applied`, `undo` reads `muesli-cli speakers clear <id> --label 'Speaker 1'` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 6: within a few seconds the **Speaker 1** lines read `Captain Teasel`.
- Step 7: exit status 4, `ok` is `false`, `command` reads `muesli-cli speakers assign`, `error.code` is `invalid_input` and the message says `Speaker 1` is already named.
- Step 8: exit status 0 and `after` has no `state`.
- Step 9: `Speaker 1` has no `name` and `voiceSampleConfirmed` is `false`. The lane app shows **Speaker 1** again.
- Step 10: exit status 3, `ok` is `false`, `command` reads `muesli-cli speakers assign`, `error.code` is `not_found` and `error.message` reads `No person has that name or address.` Nothing the command printed holds an `@`.
- Step 11: exit status 0, `dryRun` is `true`, `changed` is `true`, `after.name` is `Ada Synthetic` and `after` has no `personID`, `createdPerson.personID` is `null`, `createdPerson.name` is `Ada Synthetic`, `removedPerson` is `null`, `undo` is `null` and `undoNote` starts with `A dry run prints no undo`.
- Step 12: exit status 0 and `data` holds no row for `Ada Synthetic`.
- Step 13: exit status 0, `createdPerson.personID` is an id and `after.personID` is the same id, `after.name` is `Ada Synthetic`, `after.locked` is `true`, `undo` reads `muesli-cli speakers clear <id> --label 'Speaker 1' --remove-person '<that id>'` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, and `undoNote` is `null`.
- Step 14: within a few seconds the **Speaker 1** lines read `Ada Synthetic`. The gray line under the meeting title may list `Ada Synthetic` only after you open the meeting again, which is a known limit and not a fail.
- Step 15: exit status 0, `createdPerson` is `null` and `after.personID` is the id from step 13, so no second person is made.
- Step 16: exit status 0, `createdPerson` is `null` and `after.name` is `Ada Synthetic`.
- Step 17: exit status 0, `ok` is `true`, `changed` is `true`, `before.name` is `Ada Synthetic`, `after` has no `state`, `removedPerson` is `null`, and `meta.warnings` holds one entry that starts with `Person <id from step 13> was kept, because something else still uses them` and ends with `the person keeps their place in this meeting's people.` `undoNote` does not start with `No command brings back a removed person`, and `undo` is either `null` or `muesli-cli speakers assign <id> --label 'Speaker 1' --person '<id from step 13>' --route <route>` followed by `--db-path` and `--support-dir` with the paths of `D` and `S`, with no `--remove-person`. Within a few seconds the **Speaker 1** lines of the lane app read **Speaker 1** again.
- Step 18: exit status 0 and `data` holds one row for `Ada Synthetic`, with the id from step 13.
- Step 19: exit status 0, `dryRun` is `true` and `before.name` is `Ada Synthetic`.
- Step 20: exit status 0 and `before.name` is `Ada Synthetic`.
- Step 21: exit status 0, `createdPerson` is `null`, `after.personID` is the id from step 13 and `after.name` is `Ada Synthetic`.
- Step 22: exit status 0, `removedPerson.personID` is the id from step 13, `removedPerson.name` is `Ada Synthetic`, `after` has no `state`, no entry of `meta.warnings` starts with `Person`, `undo` is `null` and `undoNote` holds `No command brings back a removed person`, after the label change's own note when that change has no exact undo, and ends with `makes a new person with another id.`
- Step 23: exit status 0 and `data` holds no row for `Ada Synthetic`.
- Step 24: exit status 3, `ok` is `false`, `error.code` is `not_found`, `error.message` reads `No person is called "<id from step 13>".` and `error.fix` starts with `--create takes a name, never a person id.`
- Step 25: exit status 4, `ok` is `false`, `error.code` is `invalid_input` and `error.message` reads `--create takes a name, never an address or a phone number.` Nothing the command printed holds an `@`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the write shows `Captain Teasel` in the open lane app without a reload, the second assign is refused, the undo leaves **Speaker 1** without a name and the unknown address is refused without being printed back, and when the `--create` dry run makes no person, the real run makes exactly one, the undo clears **Speaker 1** and keeps the person with the warning while **Speaker 2** holds them, the later undo removes them, `--create` with the deleted id is not found and the address with `--create` is refused without being printed back.
- FAIL when the dry run writes, the lane app keeps **Speaker 1** after the write until you reopen the meeting, the second assign succeeds, the undo leaves the name, a refusal exits without a JSON envelope or the output repeats the address. Also FAIL when step 12 lists `Ada Synthetic`, step 15 or 16 makes a second person, step 17 is refused, leaves the name on **Speaker 1** or deletes the person, step 23 still lists `Ada Synthetic` or step 24 makes a person.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. Run `muesli-cli speakers people --query Capt --db-path "$D" --support-dir "$S"` and pass the `personID` with `--person` if the name is not found.
3. Reopen the meeting in the lane. When the name shows only then, the lane app lacks the relay of the command line notice.
4. When step 22 keeps the person again, run `muesli-cli speakers show <id> --db-path "$D" --support-dir "$S"` and look for `Ada Synthetic` as a name or a suggestion on any label. Something still uses the person, so clear that label, assign **Speaker 1** to the person by id as in step 21 and run step 22 again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the fixture file holds one voice.
- Undo: Run `muesli-cli speakers clear <id> --label "Speaker 2" --db-path "$D" --support-dir "$S"` if **Speaker 2** still reads a name. Run the undo of step 13 if `Ada Synthetic` still names **Speaker 1**. If step 23 or a later `speakers people --query "Ada"` still lists the person, run step 21 and then the undo of step 13. Otherwise run `muesli-cli speakers clear <id> --label "Speaker 1" --db-path "$D" --support-dir "$S"` if **Speaker 1** reads another name. Delete the fixture meeting in the lane when your run is over.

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
