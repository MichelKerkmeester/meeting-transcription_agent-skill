---
title: "MUE-255 -- List dictionary words"
description: "This scenario checks List dictionary words for MUE-255: three invented words of a lane dictionary come back in the Dictionary screen's order with its counts, each filter narrows them, a loosely typed tag still names its tag, and a bad limit, a missing folder, a blank tag and an unknown flag are refused"
version: 1.0.0.0
---

# MUE-255 -- List dictionary words

---

## 1. OVERVIEW

This scenario checks that list returns the words of a lane dictionary with the Dictionary screen's sort, filters, count label and tag counts, and that it refuses a bad limit, a folder without settings, a blank tag and an unknown flag, each with its own exit status. It adds three invented words first and removes them at the end. It matters because every dictionary write starts from what this command prints.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex`, `Plinthwick`, `Zentrabox` and `Quillmere`, and no word carries the tag `lantern` or `orchard`.

- Feature ID: MUE-255
- Feature Name: List dictionary words
- Scenario Objective: The three invented words come back with the tag filter in the screen's order and count label, each other filter and sort gives the screen's rows, an unknown tag is dropped with a warning, a tag typed with other case and spaces still names its tag, and the bad limit, the missing folder, the blank tag and the unknown flag are refused with their own exit status.
- Exact Prompt: `I want to see the words in my muesli dictionary from the command line, filtered and sorted the way the Dictionary screen does it.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary list --support-dir "$S"` and note `total`. This is your start total.
3. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 90 --tag lantern --dry-run --support-dir "$S"`.
4. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 90 --tag lantern --support-dir "$S"`.
5. Run `muesli-cli dictionary add Zentrabox --replacement Zentrabox --threshold 75 --tag lantern --dry-run --support-dir "$S"`.
6. Run `muesli-cli dictionary add Zentrabox --replacement Zentrabox --threshold 75 --tag lantern --support-dir "$S"`.
7. Run `muesli-cli dictionary list --tag lantern --sort az --support-dir "$S"`.
8. Run `muesli-cli dictionary list --tag lantern --replacement with --support-dir "$S"`.
9. Run `muesli-cli dictionary list --tag lantern --threshold strict --support-dir "$S"`.
10. Run `muesli-cli dictionary list --query PLINTH --support-dir "$S"`.
11. Run `muesli-cli dictionary list --tag lantern --limit 1 --support-dir "$S"`.
12. Run `muesli-cli dictionary list --tag orchard --support-dir "$S"`.
13. Run `muesli-cli dictionary list --limit 0 --support-dir "$S"`.
14. Run `muesli-cli dictionary list --support-dir "$S/missing"`.
15. Run `muesli-cli dictionary list --tag "  LANTERN " --sort az --support-dir "$S"`.
16. Run `muesli-cli dictionary list --tag "   " --support-dir "$S"`.
17. Run `muesli-cli dictionary list --newest --support-dir "$S"`.
18. Run `muesli-cli dictionary remove Caivex Plinthwick Zentrabox --dry-run --support-dir "$S"`.
19. Run `muesli-cli dictionary remove Caivex Plinthwick Zentrabox --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0 and `countLabel` reads your start total. `dictionaryState` is `stored`, or, when the lane never stored a word, `absentKey` with `usesBuiltInDefault` set to `true`, the one word `muesli` and a line in `meta.warnings` that these are Muesli's built-in default words.
- Step 3: exit status 0, `dryRun` is `true`, `changed` is `true`, `written` is `false` and there is no `backupPath`. `added` lists `Caivex` and `Plinthwick`, each with `thresholdPercent` 90 and `tags` holding `lantern`.
- Step 4: exit status 0, `written` is `true`, `verified` is `true` and `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file in the lane folder.
- Step 5: exit status 0, `dryRun` is `true` and `added` lists `Zentrabox` with `replacement` `Zentrabox` and `thresholdPercent` 75.
- Step 6: exit status 0, `written` is `true` and `verified` is `true`.
- Step 7: exit status 0, `words` lists `Caivex`, `Plinthwick` and `Zentrabox` in that order, `shown` is 3, `total` is your start total plus 3 and `countLabel` reads `3 of <total> words`, or `3 words` when the lane held no other word. `tagCounts` holds `lantern` with `count` 3. Each row carries `id`, `word`, `thresholdPercent`, `tags` and `addedAt`.
- Step 8: exit status 0 and `words` lists `Zentrabox` alone.
- Step 9: exit status 0 and `words` lists `Caivex` and `Plinthwick`, both with `thresholdPercent` 90, and not `Zentrabox`.
- Step 10: exit status 0, `words` lists `Plinthwick` alone and `countLabel` reads `1 of <total> words`.
- Step 11: exit status 0, `words` holds `Zentrabox` alone, the newest of the three, and `shown` is still 3.
- Step 12: exit status 0, `shown` equals `total` and `meta.warnings` says no word has the tag `orchard`, so the tag filter was dropped.
- Step 13: exit status 4, `error.code` is `invalid_input` and the message says `--limit` must be 1 or more.
- Step 14: exit status 3, `error.code` is `not_found` and the message names the missing settings file.
- Step 15: exit status 0 and the same `words`, `shown` and `countLabel` as step 7, and `meta.warnings` says nothing about a dropped tag filter, because the tag is trimmed and matched with case ignored.
- Step 16: exit status 4, `error.code` is `invalid_input` and the message says a tag cannot be blank. No list comes back.
- Step 17: exit status 4, not 64, `error.code` is `invalid_input` and `error.fix` says to run `muesli-cli spec` for valid usage.
- Step 18: exit status 0, `dryRun` is `true` and `removed` lists the three words.
- Step 19: exit status 0, `written` is `true` and `verified` is `true`. The lane's **Dictionary** page lists none of the three words.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when every list matches the rows, order and count label above, the unknown tag is dropped with its warning, the loosely typed tag names `lantern`, and the bad limit, the missing folder, the blank tag and the unknown flag are refused with the status above.
- FAIL when a row is missing or out of order, a count label does not match the rows, a refused step returns data or exits with a status other than the one above, the blank tag returns the whole list, or the lane still lists one of the three words after step 19.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 4 exits with status 4 and the message says a word is already in the dictionary, an earlier run left it in the lane. Run step 19, then start again.
3. When step 12 lists no word, the tool lacks the screen's rule that drops an unknown tag. Check that the installed lane is the build that carries the dictionary commands.
4. When a refused step exits with status 1 or 64 instead of 3 or 4, the installed tool predates the exit routing of the dictionary commands. Check that the installed lane is a current build.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex`, `Plinthwick` and `Zentrabox` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. The dated backups the writes made in the lane folder belong to the lane.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-list.md`](../../feature-catalog/command-line/dictionary-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-255
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-list.md`
