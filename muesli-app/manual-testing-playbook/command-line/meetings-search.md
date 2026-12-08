---
title: "MUE-189 -- Search meetings"
description: "This scenario checks Search meetings for MUE-189: the command finds a stored meeting from the search index by words that need not sit together."
version: 1.0.0.0
---

# MUE-189 -- Search meetings

---

## 1. OVERVIEW

This scenario checks a newer search command that reads stored meetings and never changes them. It finds a meeting when every query word appears anywhere in that meeting, then returns the id, title, start time and an excerpt, so a caller can read the meeting.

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

- Feature ID: MUE-189
- Feature Name: Search meetings
- Scenario Objective: A word search returns the fixture meeting with an excerpt, while a three-word search returns the same meeting although the words are apart and a limit of zero is refused.
- Exact Prompt: `I want to find the meeting where we talked about the budget.`

### Exact Command Sequence

1. Open Muesli and click **Meetings**. Note the title of the newest row, the fixture recording.
2. Click **Search…** in the sidebar and type `budget`.
3. Wait until the results show a meeting with the title noted in step 1.
4. Open Terminal and run `muesli-cli meetings search budget`.
5. Run `muesli-cli meetings search "budget south path"`.
6. Run `muesli-cli meetings search budget --limit 0`.

### Expected Signals

- Step 3: the app shows a result whose title matches the noted title and whose excerpt includes `budget`.
- Step 4: exit status 0 and `data` holds a row whose `title` matches the noted title and whose `excerpt` includes `budget`.
- Step 5: exit status 0 and `data` holds the same meeting.
- Step 6: exit status 4 and `error.code` is `invalid_input`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the app search and both command searches return the fixture meeting with an excerpt. A limit of zero must also be refused.
- FAIL when the command is missing or a search for `budget` returns a usage error. It also fails when the app search or either command search finds no row for the fixture meeting or when a limit of zero is accepted.

### Failure Triage

1. Type `budget` in the app search again and confirm the fixture meeting still appears there.
2. Confirm the fixture recording finished transcribing, because the search reads the stored transcript.
3. Run `muesli-cli meetings search budget --limit 1` and confirm the returned row is the fixture meeting.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once, in order, and judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording has not finished transcribing.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/meetings-search.md`](../../feature-catalog/command-line/meetings-search.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-189
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/meetings-search.md`
