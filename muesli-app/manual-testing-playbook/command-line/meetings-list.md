---
title: "MUE-187 -- List meetings"
description: "This scenario checks List meetings for MUE-187: the command prints recent meetings newest first with the id and fields the other meeting commands need."
version: 1.0.0.0
---

# MUE-187 -- List meetings

---

## 1. OVERVIEW

This scenario checks that the command lists the newest meetings with the id, title, start time, duration, word count, folder, status and applied template. It matters because a caller uses the id from this list to read or update one meeting.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The Muesli sidebar is expanded.
- The **Meetings** view is not filtered to a folder.
- `muesli-cli` runs in Terminal.
- A fixture recording is in the library. Make one by reading the fixture script through Muesli, or use an earlier fixture recording.
- The fixture recording is fully transcribed and the newest meeting.

- Feature ID: MUE-187
- Feature Name: List meetings
- Scenario Objective: The list shows the fixture meeting first with a numeric id and a word count above zero, while `--limit 1` returns only that row and `--limit 0` is refused.
- Exact Prompt: `I want to find the number of my latest meeting so I can read its details.`

### Exact Command Sequence

1. Open Muesli and click **Meetings** in the sidebar. Note the title of the newest row, the fixture recording.
2. Open Terminal.
3. Run `muesli-cli meetings list`.
4. Run `muesli-cli meetings list --limit 1`.
5. Run `muesli-cli meetings list --limit 0`.

### Expected Signals

- Step 3: exit status 0 and the first row carries the title noted in step 1, an `id` and a `wordCount` above zero.
- Step 4: exit status 0 and `data` holds exactly one row.
- Step 5: exit status 4 and `error.code` is `invalid_input`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the fixture meeting is the first row with a whole-number id and a word count above zero. The `--limit 1` call must return exactly one row and the `--limit 0` call must be refused.
- FAIL when the fixture meeting is missing from the list or the first row has no id or a word count of zero. It also fails when `--limit 1` returns more than one row or `--limit 0` prints rows instead of an error.

### Failure Triage

1. Confirm the fixture recording finished transcribing in Muesli and sits above every older meeting.
2. Run `muesli-cli info` and confirm `databaseExists` is `true`.
3. Run `muesli-cli meetings list --limit 3` and confirm the rows are newest first.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is not in the library.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/meetings-list.md`](../../feature-catalog/command-line/meetings-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-187
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/meetings-list.md`
