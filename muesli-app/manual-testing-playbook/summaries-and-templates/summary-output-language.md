---
title: "MUE-102 -- Summary output language"
description: "This scenario checks Summary output language for MUE-102: the meeting notes come back in the language the run sets while the transcript stays in English."
version: 1.0.0.0
---

# MUE-102 -- Summary output language

---

## 1. OVERVIEW

The output language key adds one sentence to the template prompt so the model writes the notes in a chosen language. This scenario checks that a fresh summary of the fixture recording comes back in that language while the stored transcript is untouched. The key has no control in the app, so the scenario runs only on an install where it is already set.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A ChatGPT account is signed in and the **Summary backend** row reads **ChatGPT**.
- The fixture recording of the fixture script is in the library with its notes.
- The `meeting_summary_output_language` setting is already `German`. Muesli has no control for it and the playbook edits no file, so record `SKIP` when it is not set.

- Feature ID: MUE-102
- Feature Name: Summary output language
- Scenario Objective: A new summary of the fixture recording writes its notes in German and leaves the stored transcript in English.
- Exact Prompt: `I want my meeting notes written in another language while the transcript stays as it was.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the fixture recording.
2. Click the button whose tooltip reads **More actions**, open **Re-summarize** and choose the entry that starts with **Use Settings**.
3. Wait until the notes stop changing and read the first lines of the notes.
4. Click **Transcript** above the text and read a line there.

### Expected Signals

- Step 2: a small spinner shows in the meeting header while the summary runs.
- Step 3: the notes read in German. Headings that come from the template may stay in English.
- Step 4: the transcript still reads in English.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the notes come back in German and the transcript stays in English
- FAIL when the notes come back in English or the transcript text changes

### Failure Triage

1. Check that the setting holds `German` and not an empty value.
2. Run **Re-summarize** once more and read the notes again.
3. Check that the **Summary backend** row still reads **ChatGPT** and that the account is signed in.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the output language setting is not set.
- Undo: the run rewrote the notes of the fixture recording only. Delete the fixture recording when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/summary-output-language.md`](../../feature-catalog/summaries-and-templates/summary-output-language.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-102
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/summary-output-language.md`
