---
title: "MUE-184 -- Show resolved paths"
description: "This scenario checks Show resolved paths for MUE-184: the command reports the support folder and database file it resolved and an override moves both."
version: 1.0.0.0
---

# MUE-184 -- Show resolved paths

---

## 1. OVERVIEW

This scenario checks that the command prints the support folder, the database file it will open and whether that file exists. It matters because a caller runs it first to learn which library a read command will use.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and has been opened at least once, so a library exists.
- `muesli-cli` runs in Terminal.
- No folder named `muesli-playbook-empty` exists on the Desktop.

- Feature ID: MUE-184
- Feature Name: Show resolved paths
- Scenario Objective: The default call reports an existing database, and a call with `--support-dir` points at the chosen empty folder and reports no database there.
- Exact Prompt: `I want to know which library the command line will use before I read anything from it.`

### Exact Command Sequence

1. Open Terminal.
2. Run `muesli-cli info`.
3. Run `muesli-cli info --support-dir ~/Desktop/muesli-playbook-empty`.
4. Compare the `supportDirectory` and `databaseExists` values in the two outputs.

### Expected Signals

- Step 2: exit status 0 and `databaseExists` is `true`.
- Step 2: `executablePath` ends with `muesli-cli`.
- Step 3: exit status 0 and `databaseExists` is `false`.
- Step 3: `supportDirectory` ends with `muesli-playbook-empty`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the default call reports `databaseExists` as `true` and the override call reports it as `false` for the chosen empty folder. The two `supportDirectory` values must also differ.
- FAIL when the default call reports `databaseExists` as `false` or both calls report the same support folder. It also fails when the override call reports a database in the empty folder.

### Failure Triage

1. Run `muesli-cli info` again and confirm `databasePath` sits inside `supportDirectory`.
2. Confirm the folder named `muesli-playbook-empty` does not exist on the Desktop.
3. Run `muesli-cli info --support-dir ~/Desktop/muesli-playbook-empty` again and confirm the same `supportDirectory` value.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no library exists at the default support folder.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/info.md`](../../feature-catalog/command-line/info.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-184
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/info.md`
