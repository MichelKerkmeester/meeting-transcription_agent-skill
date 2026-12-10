---
title: "MUE-260 -- Import a dictionary file"
description: "This scenario checks Import a dictionary file for MUE-260: a file exported from the lane imports back with one added, one updated and the rest skipped, the dry run writes nothing, the write makes a dated backup, and a missing or bad file is refused"
version: 1.0.0.0
---

# MUE-260 -- Import a dictionary file

---

## 1. OVERVIEW

This scenario checks that import merges a dictionary file into a lane dictionary the way the Dictionary screen's import does, that its dry run writes nothing, that the write makes a dated backup and shows in the open lane app, that a second import of the same file changes nothing, and that a missing or bad file is refused. The import file is one the lane exports itself, so no file is written by hand. It matters because an import can change many words at once.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex` and `Plinthwick`, and no word carries the tag `lantern`.
- Your Desktop holds no file named `lantern-words.json` and none named `lantern-missing.json`.
- The lane app is open on its **Dictionary** page, with no text in the **Search words and replacements** field.

- Feature ID: MUE-260
- Feature Name: Import a dictionary file
- Scenario Objective: The exported file imports back with one added, one updated and every other word skipped, the dry run writes nothing, the write merges them with `verified` set to `true` and a dated backup, a second import changes nothing, and the missing and bad files are refused.
- Exact Prompt: `I want to import a list of words into my muesli dictionary from the command line and see what it adds and changes first.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 85 --tag lantern --dry-run --support-dir "$S"`.
3. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 85 --tag lantern --support-dir "$S"` and note the `id` of `Caivex` in `added`.
4. Run `muesli-cli dictionary export --output ~/Desktop/lantern-words.json --support-dir "$S"` and note `count`.
5. Run `muesli-cli dictionary edit Caivex --threshold 90 --dry-run --support-dir "$S"`.
6. Run `muesli-cli dictionary edit Caivex --threshold 90 --support-dir "$S"`.
7. Run `muesli-cli dictionary remove Plinthwick --dry-run --support-dir "$S"`.
8. Run `muesli-cli dictionary remove Plinthwick --support-dir "$S"`.
9. Run `muesli-cli dictionary import ~/Desktop/lantern-words.json --dry-run --support-dir "$S"`.
10. Run `muesli-cli dictionary show Caivex --support-dir "$S"`.
11. Run `muesli-cli dictionary import ~/Desktop/lantern-words.json --support-dir "$S"`, then look at the **Dictionary** page of the lane app without clicking anything.
12. Run `muesli-cli dictionary import ~/Desktop/lantern-words.json --dry-run --support-dir "$S"`.
13. Run `muesli-cli dictionary import ~/Desktop/lantern-missing.json --dry-run --support-dir "$S"`.
14. Run `muesli-cli dictionary import "$S" --dry-run --support-dir "$S"`.
15. Run `muesli-cli dictionary remove Caivex Plinthwick --dry-run --support-dir "$S"`.
16. Run `muesli-cli dictionary remove Caivex Plinthwick --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `written` is `true` and `verified` is `true`.
- Step 4: exit status 0, `written` is `true`, `outputPath` ends with `lantern-words.json` and `count` is the number of words in the lane.
- Step 6: exit status 0, `written` is `true` and `updated` shows `Caivex` going from 85 to 90 percent.
- Step 8: exit status 0, `written` is `true` and `removed` lists `Plinthwick`.
- Step 9: exit status 0, `dryRun` is `true`, `changed` is `true`, `written` is `false` and there is no `backupPath` and no `verified`. `importSummary` reads `addedCount` 1, `updatedCount` 1, `skippedCount` the `count` of step 4 minus 2 and `adjustedThresholdCount` 0. `added` lists `Plinthwick` with `thresholdPercent` 85 and the tag `lantern`. `updated` holds `Caivex` going from 90 to 85 percent with the id from step 3.
- Step 10: exit status 0 and `word.thresholdPercent` is still 90.
- Step 11: exit status 0, `written` is `true`, `verified` is `true`, `noticePosted` is `true`, `retried` is `false`, the same counts as step 9 and `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file in the lane folder. Within a few seconds and without a restart, the lane app shows the `Plinthwick` row again.
- Step 12: exit status 0, `changed` is `false`, `importSummary` reads `addedCount` 0, `updatedCount` 0 and `skippedCount` the `count` of step 4, there is no `backupPath` and `meta.warnings` reads "This changes no word, so nothing was written."
- Step 13: exit status 3, `error.code` is `not_found` and the message names `lantern-missing.json`.
- Step 14: exit status 4, `error.code` is `invalid_input` and the message says the lane folder's name is not a dictionary file.
- Step 16: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the dry run reports the counts above and changes nothing, the write merges the same counts with a dated backup and shows in the lane app, the second import changes nothing and the missing and bad files are refused.
- FAIL when the dry run writes or makes a backup, a count differs from the ones above, `Caivex` gets a new id, the second import writes, or a missing or bad file is accepted.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 4 is refused because a file already exists, an earlier run left `lantern-words.json` on your Desktop. Move it to the Bin in Finder and run step 4 again.
3. When step 11 exits with status 7 and `error.code` reads `config_changed`, the lane's settings changed between the read and the write and nothing was written. Run step 11 again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex` and `Plinthwick` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. Move `lantern-words.json` from your Desktop to the Bin in Finder.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-import.md`](../../feature-catalog/command-line/dictionary-import.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-260
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-import.md`
