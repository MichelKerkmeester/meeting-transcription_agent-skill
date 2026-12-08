---
title: "MUE-123 -- Vocabulary prompt for meeting models"
description: "This scenario checks Vocabulary prompt for meeting models for MUE-123: a Whisper meeting model spells the fixture product correctly in a recorded meeting"
version: 1.0.0.0
---

# MUE-123 -- Vocabulary prompt for meeting models

---

## 1. OVERVIEW

This scenario sets a Whisper model as the meeting model, adds a dictionary entry that turns the misspelled product name into the real one and records the fixture script. The dictionary terms reach a Whisper model as a vocabulary prompt that no screen in the app shows, so the check is the spelling of the product in the finished transcript. A correct spelling can also come from the replacement that runs after transcription, which is why the prompt itself cannot be proven from this run alone.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- The **Whisper Small Multilingual** model is downloaded on the **Models** page.
- The **Live transcript model** row under **Settings** and **Meetings** shows **Off**.
- No word in the dictionary is spelled `vel more`.
- The **Microphone** and **System Audio** rows under **Settings** and **General** show that access is granted.

- Feature ID: MUE-123
- Feature Name: Vocabulary prompt for meeting models
- Scenario Objective: A meeting recorded with a Whisper meeting model and the entry `vel more` in the dictionary spells the product `Velmoor` in the finished transcript.
- Exact Prompt: `I want my Whisper meeting model to know the names my meetings use.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Meetings** and read the model named in the **Final transcript** row.
2. Choose **Whisper Small Multilingual** in the **Final transcript** row.
3. Click **Dictionary** in the sidebar, click **Add new**, type `vel more` into the **Word** field, type `Velmoor` into the **Replace with** field and click the button whose help text reads **Add word**.
4. Open the muesli menu in the menu bar and choose **Start Meeting Recording**.
5. Read part A and part B of the fixture script aloud at a normal pace, then click **Stop** and wait until the meeting finishes processing.
6. Open **All Meetings** in the sidebar, open the meeting you just recorded and click **Transcript** next to **Notes**.
7. Read the lines that mention the product.

### Expected Signals

- Step 2: the **Final transcript** row shows **Whisper Small Multilingual**.
- Step 3: a row for `vel more` appears with `Velmoor` in its **Replace with** cell.
- Step 4: the meeting window opens with a recording control that reads **Stop**.
- Step 5: the header no longer shows **Stop**.
- Step 6: the meeting detail offers **Notes** and **Transcript** above the text.
- Step 7: every line that mentions the product spells it `Velmoor`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the finished transcript of the Whisper meeting spells the product `Velmoor` in every line that mentions it.
- FAIL when the transcript spells the product in another way, such as `vel more`.

### Failure Triage

1. Read the **Final transcript** row again, because a model chosen after a recording started never reaches the meeting that is already running.
2. Read the fixture script once more and check that the product name was spoken clearly.
3. Record the script once more with the same settings, because one unclear minute of audio can hide the term from the model.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Whisper model is downloaded, so the **Final transcript** row offers no Whisper choice.
- Undo: Open the meeting, use the three dots menu at the top, choose **Delete Meeting** and confirm **Delete**. Then open **Dictionary** and delete the `vel more` row with the trash button whose help text reads **Delete word**. Set **Final transcript** back to the model you read in step 1.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/whisper-meeting-vocabulary.md`](../../feature-catalog/dictionary/whisper-meeting-vocabulary.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-123
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/whisper-meeting-vocabulary.md`
