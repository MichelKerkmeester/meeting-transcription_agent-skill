---
title: "MUE-188 -- Get a meeting"
description: "This scenario checks Get a meeting for MUE-188: the command returns one meeting with the raw transcript and the applied template fields."
version: 1.0.0.0
---

# MUE-188 -- Get a meeting

---

## 1. OVERVIEW

This scenario checks that the command reads one meeting by the id from the list and prints its full record, including the raw transcript and the applied template. It matters because a caller uses this payload to quote or process one meeting.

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

- Feature ID: MUE-188
- Feature Name: Get a meeting
- Scenario Objective: The detail payload matches the newest meeting and holds a transcript with the fixture words, while an unknown id returns a not-found error that points at the list command.
- Exact Prompt: `I want to read the full transcript of my latest meeting from the terminal.`

### Exact Command Sequence

1. Open Muesli and click **Meetings**. Note the title of the newest row, the fixture recording.
2. Open Terminal.
3. Run `muesli-cli meetings list --limit 1` and note the `id`.
4. Run `muesli-cli meetings get <id>` with the id from step 3.
5. Run `muesli-cli meetings get 0`.

### Expected Signals

- Step 4: exit status 0 and `data.title` matches the title noted in step 1.
- Step 4: `data.rawTranscript` includes `lantern` and `data.wordCount` is above zero.
- Step 5: exit status 3 and `error.code` is `not_found`, with `error.fix` naming `muesli-cli meetings list`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the detail payload carries the newest meeting title, a transcript that includes `lantern` and a word count above zero. The unknown id must return a not-found error whose fix names the list command.
- FAIL when the payload has a different title or an empty transcript or a word count of zero. It also fails when an unknown id returns a meeting instead of a not-found error or the fix does not name the list command.

### Failure Triage

1. Run `muesli-cli meetings list --limit 3` and confirm the id used in step 4 belongs to the fixture meeting.
2. Confirm the transcript shows in Muesli for that meeting.
3. Run `muesli-cli meetings get <id>` again and confirm `data.id` equals the id.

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
| [`command-line/meetings-get.md`](../../feature-catalog/command-line/meetings-get.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-188
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/meetings-get.md`
