---
title: "MUE-257 -- Add dictionary words"
description: "This scenario checks Add dictionary words for MUE-257: a dry run predicts two new words, the write adds them with a dated backup and the open lane app shows them without a reload, four bad adds are refused with status 4, the words survive a save of another setting, and a temporary folder with no dictionary shows how an add over the built-in default is named and stored"
version: 1.0.0.0
---

# MUE-257 -- Add dictionary words

---

## 1. OVERVIEW

This scenario checks that add puts new words into a lane dictionary, that its dry run writes nothing, that the write makes a dated backup and shows the words in the open lane app without a reload, that the words stay when the lane app saves another setting, and that it refuses a word already present, a threshold outside 70 to 95, a blank word and a threshold that is not a number. In a temporary folder of its own it checks that an add over Muesli's built-in default names the word to edit and stores the list. It matters because the command writes the settings the running app also writes.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex`, `Plinthwick` and `Quillmere`, and no word carries the tag `lantern`.
- The lane app is open on its **Dictionary** page, with no text in the **Search words and replacements** field.

- Feature ID: MUE-257
- Feature Name: Add dictionary words
- Scenario Objective: The dry run predicts `Caivex` and `Plinthwick` and writes nothing, the write adds them with `verified` set to `true` and a dated backup, the open lane app shows them without a reload, four bad adds are refused with status 4, `Caivex` is still found after the lane app saved another setting, and in a temporary folder with no dictionary the add of the default word names `muesli` in its fix and a write stores the list.
- Exact Prompt: `I want to add words to my muesli dictionary from the command line, even while muesli is open, without losing my other settings.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary list --support-dir "$S"` and note `total`. This is your start total.
3. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 90 --tag lantern --dry-run --support-dir "$S"`.
4. Run `muesli-cli dictionary list --support-dir "$S"`.
5. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 90 --tag lantern --support-dir "$S"`.
6. Look at the **Dictionary** page of the lane app without clicking anything.
7. Run `muesli-cli dictionary add caivex --dry-run --support-dir "$S"`.
8. Run `muesli-cli dictionary add Quillmere --threshold 99 --dry-run --support-dir "$S"`.
9. Run `muesli-cli dictionary add "   " --dry-run --support-dir "$S"`.
10. Run `muesli-cli dictionary add Quillmere --threshold high --dry-run --support-dir "$S"`.
11. In the lane app, open **Settings**, change one setting you can set back, for example one under **Appearance**, then set it back.
12. Run `muesli-cli dictionary show Caivex --support-dir "$S"`.
13. Run `muesli-cli dictionary remove Caivex Plinthwick --dry-run --support-dir "$S"`.
14. Run `muesli-cli dictionary remove Caivex Plinthwick --support-dir "$S"`, then look at the **Dictionary** page of the lane app.
15. Run `T=$(mktemp -d) && printf '{}\n' > "$T/config".json` in Terminal. This makes an empty temporary folder whose settings file holds no dictionary, so it shows Muesli's built-in default word `muesli`. It is not the lane's folder and not your own.
16. Run `muesli-cli dictionary add MUESLI --dry-run --support-dir "$T"`.
17. Run `muesli-cli dictionary add Caivex --dry-run --support-dir "$T"`.
18. Run `muesli-cli dictionary add Caivex --support-dir "$T"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `written` is `false` and there is no `backupPath` and no `verified`. `added` lists `Caivex` and `Plinthwick`, each with `thresholdPercent` 90 and `tags` holding `lantern`. `after` holds two words more than `before`.
- Step 4: exit status 0 and `total` is still your start total.
- Step 5: exit status 0, `dryRun` is `false`, `written` is `true`, `verified` is `true`, `noticePosted` is `true` and `retried` is `false`. `configPath` is in the lane folder and `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file beside it. `muesliRunning` is `false` while only the lane app is open, because the command looks for a process named exactly `Muesli` and a lane app has another name, so the command does not wait and read again. The lane app still takes the notice in. With your own Muesli open as well, `muesliRunning` is `true` and the command waits 1.5 seconds first.
- Step 6: within a few seconds and without a restart, the list shows a `Caivex` row and a `Plinthwick` row, each with a `lantern` chip, and the count label is two higher than your start total.
- Step 7: exit status 4, `error.code` is `invalid_input`, the message says `caivex` is already in the dictionary as `Caivex` with its id, and `error.fix` points to `muesli-cli dictionary edit <id>`.
- Step 8: exit status 4, `error.code` is `invalid_input` and the message says 99 percent is outside 70 to 95 percent. Nothing is clamped.
- Step 9: exit status 4, `error.code` is `invalid_input` and the message says a word cannot be blank.
- Step 10: exit status 4, not 64, `error.code` is `invalid_input` and `error.fix` says to run `muesli-cli spec` for valid usage.
- Step 12: exit status 0, `word.word` is `Caivex` and `word.thresholdPercent` is 90.
- Step 13: exit status 0, `dryRun` is `true` and `removed` lists `Caivex` and `Plinthwick`.
- Step 14: exit status 0, `written` is `true` and `verified` is `true`. Within a few seconds the lane's **Dictionary** page shows neither word.
- Step 16: exit status 4, `error.code` is `invalid_input`, the message says `MUESLI` is already in the dictionary as `muesli`, and `error.fix` reads ``Use `muesli-cli dictionary edit 'muesli'` to change it.``, naming the word and not an id, because the built-in default word gets a new id on every run.
- Step 17: exit status 0, `dryRun` is `true`, `dictionaryState` is `absentKey`, `usesBuiltInDefault` is `true` and `after` holds `muesli` and `Caivex`.
- Step 18: exit status 0, `written` is `true`, `verified` is `true`, `dictionaryState` is `stored` and `usesBuiltInDefault` is `false`. `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file in the temporary folder, and `meta.warnings` says this change was made to Muesli's built-in default words and the result is now stored.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the write adds both words with `verified` set to `true` and a dated backup, the open lane app shows them without a reload, the four bad adds are refused with status 4, `Caivex` is still found after the other setting changed, and in the temporary folder the add of the default word names `muesli` in its fix and the write reports the list as stored.
- FAIL when the dry run writes or makes a backup, `verified` is not `true`, the lane app lacks the words after step 5 until you reopen it, a bad add is accepted or exits with a status other than 4, a threshold is clamped, `Caivex` is gone after step 11, the fix of step 16 names an id, or step 18 still reports `absentKey`.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 5 exits with status 7 and `error.code` reads `config_changed`, the lane's settings changed between the read and the write and nothing was written. Run step 5 again.
3. When step 5 exits with status 8 and `error.code` reads `config_overwritten`, a running app saved its own copy over the change twice. The message names the backup. Close the lane app, then run step 5 again.
4. When the lane app shows the words only after a restart, or `Caivex` is gone after step 11, the lane app did not take in the command's notice. Check that the installed lane is the build that carries the dictionary commands.
5. When a refused step exits with status 1 or 64 instead of 4, the installed tool predates the exit routing of the dictionary commands. Check that the installed lane is a current build.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex` and `Plinthwick` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. Set the setting of step 11 back to your value if it differs. Run `rm -r "$T"` to delete the temporary folder of step 15 with its backup.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-add.md`](../../feature-catalog/command-line/dictionary-add.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-257
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-add.md`
