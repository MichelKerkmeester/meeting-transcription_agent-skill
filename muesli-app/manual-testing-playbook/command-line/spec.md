---
title: "MUE-183 -- Show the command spec"
description: "This scenario checks Show the command spec for MUE-183: the command list prints as JSON and names the meetings search command."
version: 1.0.0.0
---

# MUE-183 -- Show the command spec

---

## 1. OVERVIEW

This scenario checks that one command prints the whole command list as JSON, with a usage line, a summary and examples for each entry. It matters because a caller reads this list before choosing a command, and this build adds a search command that must appear here.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed.
- `muesli-cli` runs in Terminal.

- Feature ID: MUE-183
- Feature Name: Show the command spec
- Scenario Objective: The printed JSON lists every command and carries a `meetings search` entry with its usage line, summary and example.
- Exact Prompt: `I want to see the whole command list and what each command is for before I run one.`

### Exact Command Sequence

1. Open Terminal.
2. Run `muesli-cli spec`.
3. Read the `data.commands` list and find the entry named `meetings search`.
4. Read that entry's `usage`, `summary` and `examples` fields.

### Expected Signals

- Step 2: exit status 0 and `data.commands` is a list of more than ten entries.
- Step 3: the list holds an entry named `meetings search`.
- Step 4: the `usage` field names `meetings search`, the `--limit` range, the `--from` bound and the `--until` bound, the `summary` field reads `Search meetings by words. Read-only.` and the `examples` field holds `muesli-cli meetings search budget --limit 3`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the JSON lists more than ten commands and its `meetings search` entry carries a usage line with `--from` and `--until`, the read-only summary and an example.
- FAIL when the command prints no JSON or the list holds ten or fewer commands. It also fails when the list has no `meetings search` entry or that entry lacks its usage line, summary or example.

### Failure Triage

1. Run `muesli-cli spec` again and confirm the output holds an `"ok"` field set to `true` and a `data` object.
2. Confirm Terminal runs the binary from the folder named in the root playbook, not an older copy.
3. Search the output for `search` and confirm the entry is `meetings search`, not `time-turner search`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the terminal cannot find `muesli-cli`.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/spec.md`](../../feature-catalog/command-line/spec.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-183
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/spec.md`
