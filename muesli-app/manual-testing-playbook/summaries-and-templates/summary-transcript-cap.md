---
title: "MUE-103 -- Transcript length guard"
description: "This scenario checks Transcript length guard for MUE-103: a long transcript is cut for the summary and the notes end with one line that states how many characters were left out."
version: 1.0.0.0
---

# MUE-103 -- Transcript length guard

---

## 1. OVERVIEW

The transcript cap keeps a long transcript inside a character limit and names the characters that never reached the model. This scenario uses a limit below the length of the fixture script and checks the line the notes carry afterwards. The key has no control in the app, so the scenario runs only on an install where it is already set.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A ChatGPT account is signed in and the **Summary backend** row reads **ChatGPT**.
- The fixture recording of the fixture script is in the library with its notes.
- The `meeting_summary_max_transcript_characters` setting is already `200`. Muesli has no control for it and the playbook edits no file, so record `SKIP` when it is not set.

- Feature ID: MUE-103
- Feature Name: Transcript length guard
- Scenario Objective: A new summary of the fixture recording stays inside the set limit and its notes end with one line that counts the characters that were not sent.
- Exact Prompt: `I want to keep a long transcript small before it goes to the model and see what was left out.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the fixture recording.
2. Click the button whose tooltip reads **More actions**, open **Re-summarize** and choose the entry that starts with **Use Settings**.
3. Wait until the notes stop changing and scroll to the end of the notes.
4. Read the last line of the notes.

### Expected Signals

- Step 2: a small spinner shows in the meeting header while the summary runs.
- Step 3: the notes end with a quoted line below the last section.
- Step 4: that line starts with **Summary made from a capped transcript:** and names a number of characters that were not sent to the model.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the end of the notes holds one line that starts with **Summary made from a capped transcript:** and counts the characters that were not sent
- FAIL when no such line appears at the end of the notes, or the line appears more than once

### Failure Triage

1. Check that the setting holds `200` and that the fixture recording holds the whole fixture script.
2. Run **Re-summarize** once more and read the last lines again.
3. Check that the **Summary backend** row still reads **ChatGPT** and that the account is signed in.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the transcript cap setting is not set.
- Undo: the run rewrote the notes of the fixture recording only. Delete the fixture recording when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/summary-transcript-cap.md`](../../feature-catalog/summaries-and-templates/summary-transcript-cap.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-103
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/summary-transcript-cap.md`
