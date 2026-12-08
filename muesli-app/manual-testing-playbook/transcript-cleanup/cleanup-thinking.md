---
title: "MUE-138 -- Cleanup thinking level"
description: "This scenario checks Cleanup thinking level for MUE-138: the Thinking row offers the levels of the chosen OpenAI cleanup model and keeps the chosen level."
version: 1.0.0.0
---

# MUE-138 -- Cleanup thinking level

---

## 1. OVERVIEW

This scenario opens the **Thinking** row that only some cleanup models offer, moves the level up and then dictates with the OpenAI source. The reply itself does not show the level, so the scenario checks the control and that cleanup still returns cleaned words at that level.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key, permission

Preconditions:
- Muesli is installed and open.
- An OpenAI API key is entered in the **API Key** row and has credit.
- **AI transcript cleanup** is on.
- **Cleanup source** is **OpenAI** and **Cleanup model** is **GPT-6.1 Sol (default)**.
- The **Thinking** value is **Medium**.
- Muesli has Microphone and Accessibility access.
- The words you dictate come from the fixture script.
- You know your dictation shortcut. The **Dictation** section of **Shortcuts** shows **Hold to record, release to transcribe**.

- Feature ID: MUE-138
- Feature Name: Cleanup thinking level
- Scenario Objective: The **Thinking** row shows the levels of the selected OpenAI model, keeps **High** across a model switch and cleanup still returns a cleaned reply.
- Exact Prompt: `I want to raise the thinking level for my cleanup model and still get clean text.`

### Exact Command Sequence

1. Click **Settings**, choose **Dictations** and find the **Thinking** row under **Dictation Cleanup**. Read its value.
2. Drag the **Thinking** slider one step to the right.
3. Click the **Cleanup model** menu and choose **Chat Latest (Instant)**.
4. Choose **GPT-6.1 Sol (default)** again and read the **Thinking** row.
5. Open TextEdit, click in a new document and dictate `We keep the Kestrelite frames, scratch that, we drop the painted glass`.
6. Read the inserted words.

### Expected Signals

- Step 1: the **Thinking** row ends with `Medium`.
- Step 2: the value changes to **High** and stays after you click elsewhere.
- Step 3: after choosing **Chat Latest (Instant)**, no **Thinking** row shows.
- Step 4: the row returns with **High**.
- Step 6: the insertion contains `drop the painted glass` and no `scratch that`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Thinking** row shows **High**, hides for **Chat Latest (Instant)**, returns as **High** and the dictation is cleaned.
- FAIL when the row is missing for a model that lists levels, the level resets or the dictation keeps `scratch that` and both choices.

### Failure Triage

1. Check that the **API Key** row is filled and that the key has credit.
2. Check that the **Cleanup model** row still reads **GPT-6.1 Sol (default)**, because each model offers its own levels.
3. Check that the newest row in **Dictations** holds the same words as TextEdit.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenAI API key is held.
- Undo: Set **Thinking** back to **Medium** and **Cleanup model** back to **GPT-6.1 Sol (default)**. Delete the new dictation from **Dictations**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/cleanup-thinking.md`](../../feature-catalog/transcript-cleanup/cleanup-thinking.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-138
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/cleanup-thinking.md`
