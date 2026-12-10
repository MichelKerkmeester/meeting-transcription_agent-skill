---
title: "MUE-262 -- Try the dictionary on a text"
description: "This scenario checks Try the dictionary on a text for MUE-262: each replacement of a typed text and of the lane's fixture meeting comes back with its line, the words heard, the entry and whether it changes the text, and nothing is saved"
version: 1.0.0.0
---

# MUE-262 -- Try the dictionary on a text

---

## 1. OVERVIEW

This scenario checks that apply runs a lane dictionary over a typed text and over the transcript of the lane's fixture meeting, lists each replacement with its line, the words heard, the entry, the text written, the similarity and the kind of match, keeps timestamps and speaker labels, and saves nothing. It adds two invented entries first and removes them at the end. It matters because a person checks a new word here before a meeting depends on it.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Run this scenario only against a scratch library that holds fixture data alone, never against your own library. Use a fixed dev lane of this fork, for example `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder and `D` the path of its library file. Type `S=`, drag the lane folder from Finder into the window and press Return. Type `D=`, drag the library file of that folder, the file whose name ends in `.db` and that is not a backup, and press Return. Every `muesli-cli` step carries `--db-path "$D" --support-dir "$S"`, and no step runs without them.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Zentrabox` and `budget`.
- In the lane, the library holds one completed meeting imported from the fixture audio file with **Import**, then **Audio file…**. Its transcript holds the word `budget`.
- The fixture meeting is open in the lane app with **Transcript** selected.

- Feature ID: MUE-262
- Feature Name: Try the dictionary on a text
- Scenario Objective: The typed text turns `zentrabax` into `Zentrabox` as a fuzzy match, the changed-only list drops the exact match, two sources are refused, the fixture meeting shows `budget` turned into `Caivex` with its timestamps and speaker labels kept, and the meeting in the lane app still reads `budget`.
- Exact Prompt: `I want to see what my muesli dictionary would change in a piece of text before I rely on it in a meeting.`

### Exact Command Sequence

1. Run `muesli-cli info --db-path "$D" --support-dir "$S"`.
2. Run `muesli-cli meetings list --limit 1 --db-path "$D" --support-dir "$S"` and note the `id` of the only row.
3. Run `muesli-cli dictionary add Zentrabox --threshold 80 --dry-run --db-path "$D" --support-dir "$S"`.
4. Run `muesli-cli dictionary add Zentrabox --threshold 80 --db-path "$D" --support-dir "$S"` and note the `id` in `added`.
5. Run `muesli-cli dictionary add budget --replacement Caivex --dry-run --db-path "$D" --support-dir "$S"`.
6. Run `muesli-cli dictionary add budget --replacement Caivex --db-path "$D" --support-dir "$S"`.
7. Run `muesli-cli dictionary apply --text "we ordered the zentrabax lanterns" --db-path "$D" --support-dir "$S"`.
8. Run `muesli-cli dictionary apply --text "the Zentrabox budget" --db-path "$D" --support-dir "$S"`.
9. Run `muesli-cli dictionary apply --text "the Zentrabox budget" --only-changed --db-path "$D" --support-dir "$S"`.
10. Run `muesli-cli dictionary apply --text "we met zentrabax" --stdin --db-path "$D" --support-dir "$S"`.
11. Run `muesli-cli dictionary apply --meeting <id> --only-changed --db-path "$D" --support-dir "$S"`.
12. Look at the open transcript in the lane app without clicking anything.
13. Run `muesli-cli dictionary remove Zentrabox budget --dry-run --db-path "$D" --support-dir "$S"`.
14. Run `muesli-cli dictionary remove Zentrabox budget --db-path "$D" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0, `databaseExists` is `true` and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 4: exit status 0, `written` is `true` and `verified` is `true`.
- Step 6: exit status 0, `written` is `true` and `verified` is `true`.
- Step 7: exit status 0, `source` is `text`, `changedLineCount` is 1 and `text` reads `we ordered the Zentrabox lanterns`. `replacements` holds one row with `line` 1, `heard` `zentrabax`, `entry` `Zentrabox`, `written` `Zentrabox`, `kind` `fuzzy`, a `similarity` below 1 and `changesText` set to `true`, and `entryID` is the id from step 4.
- Step 8: exit status 0, `text` reads `the Zentrabox Caivex` and `replacements` holds a row for `Zentrabox` with `kind` `exact` and `changesText` set to `false`, and a row with `heard` `budget`, `written` `Caivex` and `changesText` set to `true`.
- Step 9: exit status 0, `onlyChanged` is `true` and `replacements` holds the `budget` row alone.
- Step 10: exit status 4, `error.code` is `invalid_input` and the message says to use exactly one of `--text`, `--stdin` or `--meeting`.
- Step 11: exit status 0, `source` is `meeting`, `meetingID` is the id from step 2 and `changedLineCount` is 1 or more. Each row of `replacements` has `entry` `budget`, `changesText` set to `true` and a `written` that holds `Caivex`. Each line of `text` starts with the timestamp and speaker label it has in the lane app's transcript.
- Step 12: the transcript still reads `budget` and nowhere reads `Caivex`.
- Step 13: exit status 0, `dryRun` is `true` and `removed` lists `Zentrabox` and `budget`.
- Step 14: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when each replacement comes back on its line with the fields above, the changed-only list drops the exact match, two sources are refused, the meeting's lines keep their timestamps and speaker labels, and the meeting in the lane app still reads `budget`.
- FAIL when a replacement is missing or lands on the wrong line, the exact match shows as changing the text, two sources are accepted, a timestamp or speaker label changes, or the lane app's transcript reads `Caivex`.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` and `D` point at the wrong folder: set them again before any other step.
2. When step 7 lists no replacement, run `muesli-cli dictionary show Zentrabox --db-path "$D" --support-dir "$S"` and check that `thresholdPercent` is 80.
3. When step 11 lists no replacement, the fixture meeting's transcript lacks the word `budget`. Search the open transcript in the lane app for it, and record `SKIP` with that reason if it is not there.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the fixture meeting's transcript lacks `budget`.
- Undo: Remove each of `Zentrabox` and `budget` that the lane still lists with `muesli-cli dictionary remove <word> --db-path "$D" --support-dir "$S"` after its dry run. Delete the fixture meeting in the lane when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-apply.md`](../../feature-catalog/command-line/dictionary-apply.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-262
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-apply.md`
