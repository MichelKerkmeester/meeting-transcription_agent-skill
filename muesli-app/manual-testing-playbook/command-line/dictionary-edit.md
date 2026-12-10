---
title: "MUE-258 -- Edit dictionary words"
description: "This scenario checks Edit dictionary words for MUE-258: a dry run predicts a new threshold and tag, the write keeps the word's id with a dated backup, an edit that changes nothing writes nothing, eight bad edits are refused, a loosely typed tag is removed and a rename keeps the id"
version: 1.0.0.0
---

# MUE-258 -- Edit dictionary words

---

## 1. OVERVIEW

This scenario checks that edit changes a word of a lane dictionary and keeps its id, that its dry run writes nothing, that the write makes a dated backup and shows in the open lane app, that an edit that changes nothing writes nothing, that it refuses the edits the contract names, blank tags included, that one word named by its text and its id counts as one word, and that a tag typed with other case and runs of spaces names its tag. It adds two invented words first and removes them at the end. It matters because an edit rewrites a word the running app also holds.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex`, `Plinthwick`, `Plinthwick Glass` and `Quillmere`, and no word carries the tag `lantern` or `orchard`.
- The lane app is open on its **Dictionary** page, with no text in the **Search words and replacements** field.

- Feature ID: MUE-258
- Feature Name: Edit dictionary words
- Scenario Objective: The dry run predicts `Caivex` at 90 percent with the tag `orchard` and writes nothing, the write keeps its id with `verified` set to `true` and a dated backup, the open lane app shows the new tag, a repeated edit writes nothing, eight bad edits are refused, one word named by text and by id renames, a tag typed with other case and spaces is removed and a rename keeps the id.
- Exact Prompt: `I want to change the threshold, tags and spelling of a word in my muesli dictionary from the command line.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 85 --tag lantern --dry-run --support-dir "$S"`.
3. Run `muesli-cli dictionary add Caivex Plinthwick --threshold 85 --tag lantern --support-dir "$S"` and note the `id` of `Caivex` and of `Plinthwick` in `added`.
4. Run `muesli-cli dictionary edit Caivex --threshold 90 --add-tag orchard --dry-run --support-dir "$S"`.
5. Run `muesli-cli dictionary show Caivex --support-dir "$S"`.
6. Run `muesli-cli dictionary edit Caivex --threshold 90 --add-tag orchard --support-dir "$S"`, then look at the **Dictionary** page of the lane app without clicking anything.
7. Run `muesli-cli dictionary edit Caivex --threshold 90 --dry-run --support-dir "$S"`.
8. Run `muesli-cli dictionary edit Caivex --threshold 99 --dry-run --support-dir "$S"`.
9. Run `muesli-cli dictionary edit Caivex Plinthwick --rename Quillmere --dry-run --support-dir "$S"`.
10. Run `muesli-cli dictionary edit Caivex --rename plinthwick --dry-run --support-dir "$S"`.
11. Run `muesli-cli dictionary edit Caivex --dry-run --support-dir "$S"`.
12. Run `muesli-cli dictionary edit Plinthwick --replacement Plinth --clear-replacement --dry-run --support-dir "$S"`.
13. Run `muesli-cli dictionary edit Quillmere --threshold 90 --dry-run --support-dir "$S"`.
14. Run `muesli-cli dictionary edit Caivex <id> --rename Quillmere --dry-run --support-dir "$S"`, with the id of `Caivex` from step 3.
15. Run `muesli-cli dictionary edit Caivex --remove-tag "  ORCHARD  " --dry-run --support-dir "$S"`.
16. Run `muesli-cli dictionary edit Caivex --remove-tag "   " --dry-run --support-dir "$S"`.
17. Run `muesli-cli dictionary edit Caivex --add-tag "" --dry-run --support-dir "$S"`.
18. Run `muesli-cli dictionary edit Plinthwick --rename "Plinthwick Glass" --replacement Plinthwick --dry-run --support-dir "$S"`.
19. Run `muesli-cli dictionary edit Plinthwick --rename "Plinthwick Glass" --replacement Plinthwick --support-dir "$S"`.
20. Run `muesli-cli dictionary remove Caivex "Plinthwick Glass" --dry-run --support-dir "$S"`.
21. Run `muesli-cli dictionary remove Caivex "Plinthwick Glass" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `written` is `true` and `verified` is `true`.
- Step 4: exit status 0, `dryRun` is `true`, `changed` is `true`, `written` is `false` and there is no `backupPath` and no `verified`. `updated` holds one entry whose `before` has `thresholdPercent` 85 and `tags` `lantern`, and whose `after` has `thresholdPercent` 90 and `tags` `lantern` and `orchard`. Both carry the id of `Caivex` from step 3.
- Step 5: exit status 0, `word.thresholdPercent` is still 85 and `word.tags` holds `lantern` alone.
- Step 6: exit status 0, `written` is `true`, `verified` is `true`, `noticePosted` is `true`, `retried` is `false` and `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file in the lane folder. The id in `updated` is the one from step 3. Within a few seconds the `Caivex` row of the lane app shows an `orchard` chip beside `lantern`.
- Step 7: exit status 0, `changed` is `false`, `written` is `false`, there is no `backupPath` and `meta.warnings` reads "This changes no word, so nothing was written."
- Step 8: exit status 4, `error.code` is `invalid_input` and the message says 99 percent is outside 70 to 95 percent.
- Step 9: exit status 4, `error.code` is `invalid_input` and the message says `--rename` changes one word and 2 were given.
- Step 10: exit status 4, `error.code` is `invalid_input` and the message says `plinthwick` is already in the dictionary as `Plinthwick`.
- Step 11: exit status 4, `error.code` is `invalid_input` and the message says nothing to change was given.
- Step 12: exit status 4, `error.code` is `invalid_input` and the message says `--replacement` and `--clear-replacement` cannot be used together.
- Step 13: exit status 3, `error.code` is `not_found` and `error.fix` names `muesli-cli dictionary list` to see every word with its id.
- Step 14: exit status 0, `dryRun` is `true` and `updated` holds one entry, `before.word` `Caivex` and `after.word` `Quillmere`, with the id of `Caivex` from step 3, because the text and the id name one word.
- Step 15: exit status 0, `dryRun` is `true` and `updated` holds `Caivex` with `before.tags` `lantern` and `orchard` and `after.tags` `lantern` alone.
- Step 16: exit status 4, `error.code` is `invalid_input` and the message says a tag cannot be blank.
- Step 17: exit status 4, `error.code` is `invalid_input` and the message says a tag cannot be blank.
- Step 18: exit status 0, `dryRun` is `true` and `updated` holds `before.word` `Plinthwick` and `after.word` `Plinthwick Glass` with `after.replacement` `Plinthwick`, both with the id of `Plinthwick` from step 3.
- Step 19: exit status 0, the same `updated` entry as step 18, `written` is `true` and `verified` is `true`. Within a few seconds the lane app shows a `Plinthwick Glass` row and no `Plinthwick` row.
- Step 20: exit status 0, `dryRun` is `true` and `removed` lists `Caivex` and `Plinthwick Glass`.
- Step 21: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the write changes `Caivex` and keeps its id with a dated backup, the lane app shows the new tag without a reload, the repeated edit writes nothing, every bad edit is refused with the status above, one word named by text and by id renames, the loosely typed tag is removed and the rename keeps the id.
- FAIL when the dry run writes or makes a backup, an edit gives the word a new id, the repeated edit writes, a threshold is clamped, a bad edit is accepted, step 14 is refused as two words, or step 15 changes no tag.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 3 is refused because a word is already in the dictionary, an earlier run left it in the lane. Remove it with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run, then start again.
3. When step 6 exits with status 7 and `error.code` reads `config_changed`, the lane's settings changed between the read and the write and nothing was written. Run step 6 again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex`, `Plinthwick` and `Plinthwick Glass` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. The dated backups the writes made in the lane folder belong to the lane.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-edit.md`](../../feature-catalog/command-line/dictionary-edit.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-258
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-edit.md`
