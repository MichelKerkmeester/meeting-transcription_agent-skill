---
title: "MUE-261 -- Export the dictionary"
description: "This scenario checks Export the dictionary for MUE-261: the lane's words come back as the Dictionary screen's portable list, a new file is written only without the dry run, an existing file is never replaced, the dry run refuses each output the real run refuses, an unreadable dictionary writes no file and the dictionary stays as it was"
version: 1.0.0.0
---

# MUE-261 -- Export the dictionary

---

## 1. OVERVIEW

This scenario checks that export returns the words of a lane dictionary as the Dictionary screen's portable list, that it writes them to a new file only without `--dry-run`, that it refuses to replace an existing file, and that it never changes the dictionary. In a temporary folder of its own it checks that a dry run refuses each output path the real run refuses, and that a dictionary that cannot be read is never written to a file. It adds two invented words first and removes them at the end. It matters because an export is the copy a person keeps or moves to another Mac.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Run this scenario only against the dictionary of a fixed dev lane of this fork, never against your own Muesli. Use a lane such as `MuesliDevB`, installed with `./scripts/dev-test.sh --lane B` from `muesli-app/` and opened once. A lane keeps its own support folder, named after the lane, beside the folder of your own Muesli, and its own dictionary.
- In one Terminal window, `S` holds the path of that lane folder. Type `S=`, drag the lane folder from Finder into the window and press Return. Every `muesli-cli` step carries `--support-dir "$S"`, and no step runs without it.
- `muesli-cli dictionary --help` lists `list`, `show`, `add`, `edit`, `remove`, `import`, `export` and `apply`, so the installed tool has the dictionary commands.
- Each write runs first with `--dry-run`, and the real write follows only when the dry run printed what this scenario expects.
- In the lane app, the **Dictionary** page lists none of the words `Caivex` and `Plinthwick`, and no word carries the tag `lantern`.
- Your Desktop holds no file named `lantern-export.json`.

- Feature ID: MUE-261
- Feature Name: Export the dictionary
- Scenario Objective: The export returns the lane's words as portable entries without ids, the dry run names the new file without writing it, the write makes it, a second write to the same file is refused, the exported file imports back as all skipped, the dictionary keeps its words, the dry run refuses a missing or locked folder, a folder, a dangling link, a long name and a path ending in a slash as the real run does, and an unreadable dictionary refuses a file but returns the default word flagged.
- Exact Prompt: `I want to export my muesli dictionary to a file from the command line without changing anything in muesli.`

### Exact Command Sequence

1. Run `muesli-cli info --support-dir "$S"`.
2. Run `muesli-cli dictionary add Caivex Plinthwick --tag lantern --dry-run --support-dir "$S"`.
3. Run `muesli-cli dictionary add Caivex Plinthwick --tag lantern --support-dir "$S"`.
4. Run `muesli-cli dictionary list --support-dir "$S"` and note `total`.
5. Run `muesli-cli dictionary export --support-dir "$S"`.
6. Run `muesli-cli dictionary export --output ~/Desktop/lantern-export.json --dry-run --support-dir "$S"`, then look at your Desktop in Finder.
7. Run `muesli-cli dictionary export --output ~/Desktop/lantern-export.json --support-dir "$S"`, then look at your Desktop in Finder.
8. Run `muesli-cli dictionary export --output ~/Desktop/lantern-export.json --support-dir "$S"` again.
9. Run `muesli-cli dictionary import ~/Desktop/lantern-export.json --dry-run --support-dir "$S"`.
10. Run `muesli-cli dictionary list --support-dir "$S"`.
11. Run `T=$(mktemp -d) && mkdir "$T/locked" "$T/broken" && chmod a-w "$T/locked" && ln -s "$T/nowhere.json" "$T/dangling.json" && printf '{"custom_words": 5}\n' > "$T/broken/config".json` in Terminal. This makes an empty temporary folder with a folder you cannot write, a link that points nowhere and a folder whose settings file holds a dictionary that cannot be read. It is not the lane's folder and not your own.
12. Run `muesli-cli dictionary export --output "$T/missing/words.json" --dry-run --support-dir "$S"`.
13. Run `muesli-cli dictionary export --output "$T/locked/words.json" --dry-run --support-dir "$S"`.
14. Run `muesli-cli dictionary export --output "$T/locked/words.json" --support-dir "$S"`.
15. Run `muesli-cli dictionary export --output "$T" --dry-run --support-dir "$S"`.
16. Run `muesli-cli dictionary export --output "$T/dangling.json" --dry-run --support-dir "$S"`.
17. Run `muesli-cli dictionary export --output "$T/$(printf '%0256d' 0 | tr 0 a).json" --dry-run --support-dir "$S"`.
18. Run `muesli-cli dictionary export --output "$T/new-folder/" --support-dir "$S"`, then run `ls "$T"`.
19. Run `muesli-cli dictionary export --output "$T/broken-words.json" --dry-run --support-dir "$T/broken"`.
20. Run `muesli-cli dictionary export --support-dir "$T/broken"`.
21. Run `muesli-cli dictionary remove Caivex Plinthwick --dry-run --support-dir "$S"`.
22. Run `muesli-cli dictionary remove Caivex Plinthwick --support-dir "$S"`.

### Expected Signals

- Step 1: exit status 0 and `supportDirectory` ends with the lane name, such as `MuesliDevB`. Stop here if it names the folder of your own Muesli.
- Step 3: exit status 0, `written` is `true` and `verified` is `true`.
- Step 5: exit status 0, `count` is the `total` of step 4, `dryRun` is `false`, `written` is `false`, there is no `outputPath` and `words` holds the entries with the keys `word`, `matching_threshold` and, where the word has them, `added_at`, `replacement` and `tags`. The `Caivex` entry holds the tag `lantern`. No entry carries an `id`.
- Step 6: exit status 0, `dryRun` is `true`, `written` is `false`, `outputPath` ends with `lantern-export.json` and there is no `words`. The Desktop shows no `lantern-export.json`.
- Step 7: exit status 0, `written` is `true` and the Desktop now shows `lantern-export.json`.
- Step 8: exit status 4, `error.code` is `invalid_input` and the message says a file already exists there and export never replaces one.
- Step 9: exit status 0, `changed` is `false` and `importSummary` reads `addedCount` 0, `updatedCount` 0 and `skippedCount` the `total` of step 4.
- Step 10: exit status 0 and `words` and `total` are the ones of step 4.
- Step 12: exit status 4, `error.code` is `invalid_input`, the message says `words.json` could not be written: No such file or directory, and `error.fix` says to pass `--output` with a path in a folder this user can write.
- Step 13: exit status 4, `error.code` is `invalid_input` and the message says `words.json` could not be written: Permission denied.
- Step 14: the same status, code and message as step 13, so the dry run refused what the real run refuses.
- Step 15: exit status 4, `error.code` is `invalid_input`, the message says the path is a folder and export writes a file, and `error.fix` names a file path inside it ending in `dictionary.json`.
- Step 16: exit status 4, `error.code` is `invalid_input` and the message says a file already exists there and export never replaces one.
- Step 17: exit status 4, `error.code` is `invalid_input` and the message says the file could not be written: File name too long.
- Step 18: exit status 4, `error.code` is `invalid_input` and the message says the path ending in `/` names a folder and export writes a file. `ls` lists `broken`, `dangling.json` and `locked`, and no `new-folder`.
- Step 19: exit status 4, `error.code` is `invalid_input` and the message says the stored dictionary cannot be read, so Muesli shows its built-in default instead.
- Step 20: exit status 0, `dictionaryState` is `undecodable`, `usesBuiltInDefault` is `true`, `words` holds the one entry `muesli` and `meta.warnings` says the stored words cannot be read, so these are Muesli's built-in default words.
- Step 22: exit status 0, `written` is `true` and `verified` is `true`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key, and no word of your own dictionary.

### Pass/Fail Criteria

- PASS when the export returns the portable entries without ids, the dry run writes no file, the write makes the new file, the second write is refused, the exported file imports as all skipped, the dictionary keeps its words, every output of steps 12 to 18 is refused with status 4 and the message above, and the unreadable dictionary refuses a file but still returns the default word flagged.
- FAIL when an entry carries an id, the dry run writes the file, the second write replaces the file, the dictionary changes between step 4 and step 10, a dry run of steps 12 to 17 exits with status 0, step 18 leaves a `new-folder` file, or step 19 exits with status 0.

### Failure Triage

1. Run step 1 again. If `supportDirectory` does not end with the lane name, `S` points at the wrong folder: set it again before any other step.
2. When step 7 is refused, an earlier run left `lantern-export.json` on your Desktop. Move it to the Bin in Finder and run step 6 again.
3. When step 13 or step 14 exits with status 0, this user can still write the locked folder, so the two steps prove nothing. Check that step 11 ran in the same Terminal window, and name the cause in the reason of the verdict.
4. When a dry run of steps 12 to 17 exits with status 0, the installed tool predates the dry run's checks of the output path. Check that the installed lane is a current build.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the lane is not installed or the installed tool lacks the dictionary commands.
- Undo: Remove each of `Caivex` and `Plinthwick` that the lane still lists with `muesli-cli dictionary remove <word> --support-dir "$S"` after its dry run. Move `lantern-export.json` from your Desktop to the Bin in Finder. Run `chmod u+w "$T/locked" && rm -r "$T"` to delete the temporary folder of step 11.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictionary-export.md`](../../feature-catalog/command-line/dictionary-export.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-261
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictionary-export.md`
