---
title: "MUE-259 -- Remove dictionary words"
description: "This scenario checks Remove dictionary words for MUE-259: a dry run predicts the removal, the write removes two words by id and by text with a dated backup and the open lane app drops them, an unknown word is refused and an add brings them back"
version: 1.0.0.0
---

# MUE-259 -- Remove dictionary words

---

## 1. OVERVIEW

This scenario checks that remove takes words out of a lane dictionary by id and by text, that its dry run writes nothing, that the write makes a dated backup and shows in the open lane app, that an unknown word is refused, and that the words come back with an add. It adds three invented words first and removes them at the end. It matters because a removal is undone only by adding the word again or from that backup.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex`, `Plinthwick`, `Zentrabox` and `Quillmere`, and no word carries the tag `lantern`.
- The lane app is open on its **Dictionary** page, with no text in the **Search words and replacements** field.

- Feature ID: MUE-259
- Feature Name: Remove dictionary words
- Scenario Objective: The dry run predicts the removal of `Zentrabox` and `Plinthwick` and writes nothing, the write leaves `Caivex` alone with `verified` set to `true` and a dated backup, the open lane app drops both rows, the unknown word fails with `not_found` and exit status 3, a call without a word fails with `invalid_input` and exit status 4, and an add brings both words back.
- Exact Prompt: `I want to remove words from my muesli dictionary from the command line and know I can get them back.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary add Caivex Plinthwick Zentrabox --tag lantern --dry-run --support-dir "$S"`.
3. Run `muesli-cli dictionary add Caivex Plinthwick Zentrabox --tag lantern --support-dir "$S"` and note the `id` of `Zentrabox` in `added`.
4. Run `muesli-cli dictionary remove <id> plinthwick --dry-run --support-dir "$S"`.
5. Run `muesli-cli dictionary show Zentrabox --support-dir "$S"`.
6. Run `muesli-cli dictionary remove <id> plinthwick --support-dir "$S"` and note `backupPath`.
7. Look at the **Dictionary** page of the lane app without clicking anything.
8. Run `muesli-cli dictionary remove Quillmere --dry-run --support-dir "$S"`.
9. Run `muesli-cli dictionary remove --dry-run --support-dir "$S"`.
10. Run `muesli-cli dictionary add Plinthwick Zentrabox --tag lantern --dry-run --support-dir "$S"`.
11. Run `muesli-cli dictionary add Plinthwick Zentrabox --tag lantern --support-dir "$S"`.
12. Run `muesli-cli dictionary remove Caivex Plinthwick Zentrabox --dry-run --support-dir "$S"`.
13. Run `muesli-cli dictionary remove Caivex Plinthwick Zentrabox --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `written` is `true` and `verified` is `true`.
- Step 4: exit status 0, `dryRun` is `true`, `changed` is `true`, `written` is `false` and there is no `backupPath` and no `verified`. `removed` lists `Plinthwick` and `Zentrabox`, and `after` still holds `Caivex`.
- Step 5: exit status 0 and `word.id` is the id from step 3, so the dry run removed nothing.
- Step 6: exit status 0, `written` is `true`, `verified` is `true`, `noticePosted` is `true`, `retried` is `false` and `backupPath` names a `config-backup-<yyyy-MM-dd-HHmmss>.json` file in the lane folder.
- Step 7: within a few seconds and without a restart, the list shows a `Caivex` row and no `Plinthwick` or `Zentrabox` row.
- Step 8: exit status 3, `error.code` is `not_found`, `error.fix` names `muesli-cli dictionary list` to see every word with its id, and nothing was written.
- Step 9: exit status 4, `error.code` is `invalid_input` and nothing was written.
- Step 10: exit status 0, `dryRun` is `true` and `added` lists `Plinthwick` and `Zentrabox`.
- Step 11: exit status 0, `written` is `true` and `verified` is `true`. `Zentrabox` has a new id, not the one from step 3, because an add makes a new word. The lane app shows both rows again.
- Step 12: exit status 0, `dryRun` is `true` and `removed` lists the three words.
- Step 13: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the dry run changes nothing, the write removes both words by id and by text with a dated backup, the lane app drops both rows without a reload, the unknown word is refused with status 3, the call without a word with status 4, and the add brings both words back.
- FAIL when the dry run writes or makes a backup, a word other than the two is removed, the lane app keeps a removed row until you reopen it, the unknown word or the call without a word is accepted, or either exits with a status other than the one above.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 3 is refused because a word is already in the dictionary, an earlier run left it in the lane. Remove it with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run, then start again.
3. When step 6 exits with status 7 and `error.code` reads `config_changed`, the lane's settings changed between the read and the write and nothing was written. Run step 6 again.
4. When step 8 or step 9 exits with status 1 or 64, the installed tool predates the exit routing of the dictionary commands. Check that the installed lane is a current build.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Bring a removed word back with `muesli-cli dictionary add <word> --tag lantern --support-dir "$S"` after its dry run, which gives it a new id. To bring back the old ids as well, close the lane app, put the backup file that `backupPath` of step 6 names in the place of the lane's settings file in Finder, under the settings file's name, and open the lane app again. Remove each invented word the lane still lists at the end with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-remove.md`](../../feature-catalog/command-line/dictionary-remove.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-259
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-remove.md`
