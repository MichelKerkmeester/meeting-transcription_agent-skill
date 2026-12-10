---
title: "MUE-256 -- Show a dictionary word"
description: "This scenario checks Show a dictionary word for MUE-256: one invented word of a lane dictionary comes back by its id or by its text with case and runs of spaces ignored, an unknown word is refused with a fix that names both list commands, and an unreadable dictionary refuses a word it cannot show"
version: 1.0.0.0
---

# MUE-256 -- Show a dictionary word

---

## 1. OVERVIEW

This scenario checks that show finds one word of a lane dictionary by its id and by its text with case and runs of spaces ignored, and that it refuses an unknown word. It also checks, in a temporary folder of its own, that a dictionary that cannot be read refuses a word it cannot show instead of calling it unknown. It adds two invented words first and removes them at the end. It matters because edit and remove find their words the same way.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex`, `Zentrabox Arch` and `Quillmere`.

- Feature ID: MUE-256
- Feature Name: Show a dictionary word
- Scenario Objective: `Caivex` comes back by its id and by `  CAIVEX `, `Zentrabox Arch` comes back by `zentrabox   arch`, `Quillmere` fails with `not_found` and a fix that names both list commands, and a temporary folder whose dictionary cannot be read refuses `Caivex` with `invalid_input` and still shows `muesli`.
- Exact Prompt: `I want to look up one word in my muesli dictionary from the command line and see its replacement, threshold and tags.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary add Caivex "Zentrabox Arch" --threshold 90 --tag lantern --dry-run --support-dir "$S"`.
3. Run `muesli-cli dictionary add Caivex "Zentrabox Arch" --threshold 90 --tag lantern --support-dir "$S"` and note the `id` of `Caivex` in `added`.
4. Run `muesli-cli dictionary show <id> --support-dir "$S"`.
5. Run `muesli-cli dictionary show "  CAIVEX " --support-dir "$S"`.
6. Run `muesli-cli dictionary show "zentrabox   arch" --support-dir "$S"`.
7. Run `muesli-cli dictionary show Quillmere --support-dir "$S"`.
8. Run `T=$(mktemp -d) && printf '{"custom_words": 5}\n' > "$T/config".json` in Terminal. This makes an empty temporary folder whose settings file holds a dictionary that cannot be read. It is not the lane's folder and not your own.
9. Run `muesli-cli dictionary show Caivex --support-dir "$T"`.
10. Run `muesli-cli dictionary show muesli --support-dir "$T"`.
11. Run `muesli-cli dictionary remove Caivex "Zentrabox Arch" --dry-run --support-dir "$S"`.
12. Run `muesli-cli dictionary remove Caivex "Zentrabox Arch" --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 2: exit status 0, `dryRun` is `true`, `written` is `false` and `added` lists `Caivex` and `Zentrabox Arch`.
- Step 3: exit status 0, `written` is `true` and `verified` is `true`.
- Step 4: exit status 0, `word.id` is the id from step 3, `word.word` is `Caivex`, there is no `word.replacement`, `word.thresholdPercent` is 90, `word.tags` holds `lantern`, `word.addedAt` is set and `dictionaryState` is `stored`.
- Step 5: exit status 0 and the same word as step 4.
- Step 6: exit status 0 and `word.word` is `Zentrabox Arch`.
- Step 7: exit status 3, `error.code` is `not_found` and `error.fix` names `muesli-cli dictionary list` to see every word with its id and `muesli-cli dictionary list --query <text>` to find a word by its text.
- Step 9: exit status 4, not 3, `error.code` is `invalid_input`, the message says the stored dictionary cannot be read, so Muesli shows its built-in default instead, and `error.fix` says to restore a backup or correct the dictionary by hand.
- Step 10: exit status 0, `word.word` is `muesli`, `dictionaryState` is `undecodable`, `usesBuiltInDefault` is `true` and `meta.warnings` says the stored words cannot be read, so these are Muesli's built-in default words.
- Step 11: exit status 0, `dryRun` is `true` and `removed` lists both words.
- Step 12: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the id and the loosely typed texts each return their word with the fields above, the unknown word fails with `not_found` and a fix that names both list commands, and the unreadable dictionary refuses a word it cannot show with `invalid_input` while it still shows the default word.
- FAIL when a loosely typed text is not found, a step returns another word, the unknown word returns data, or step 9 answers `not_found` as if the word was never added.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 3 is refused because a word is already in the dictionary, an earlier run left it in the lane. Run step 12, then start again.
3. When step 9 or step 10 says no settings file exists, step 8 did not make the file. Run step 8 again in the same Terminal window, so `T` holds the new folder.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex` and `Zentrabox Arch` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. Run `rm -r "$T"` to delete the temporary folder of step 8.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-show.md`](../../feature-catalog/command-line/dictionary-show.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-256
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-show.md`
