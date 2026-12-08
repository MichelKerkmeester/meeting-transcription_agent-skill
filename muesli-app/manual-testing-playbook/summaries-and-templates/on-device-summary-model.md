---
title: "MUE-111 -- On-device summary model"
description: "This scenario checks On-device summary model for MUE-111: a saved meeting gets new notes from a downloaded Gemma 4 model that runs on this Mac."
version: 1.0.0.0
---

# MUE-111 -- On-device summary model

---

## 1. OVERVIEW

This scenario selects the on-device Gemma backend and regenerates the notes of a saved meeting with a downloaded model. It checks that the model row lists the downloaded Gemma 4 models and that a run replaces the placeholder notes without a cloud key.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- The Mac runs macOS 15 or later.
- **Gemma 4 E2B** is downloaded in **Models**.
- A fixture recording of the Lantern Orchard script, recorded through the app, is in the library with generated notes.

- Feature ID: MUE-111
- Feature Name: On-device summary model
- Scenario Objective: A saved meeting receives new notes from a downloaded Gemma 4 model while the on-device backend is selected.
- Exact Prompt: `I want to regenerate my meeting notes with the Gemma model that runs on this Mac.`

### Exact Command Sequence

1. Note the current **Summary backend** value. Click **Settings**, choose **Meetings**, set **Summary backend** to **Gemma 4 (on-device)** and note the **Model** value that appears.
2. Check the **Model** row description and menu.
3. Choose **Gemma 4 E2B** in the **Model** menu.
4. Open the fixture recording.
5. Click the ellipsis for **More actions**, choose **Edit Notes**, replace all notes with `On-device check` and click **Done**.
6. Click the ellipsis for **More actions**, open **Re-summarize** and choose **Gemma 4 (on-device)** > **Gemma 4 E2B**.
7. Wait for the spinner with **Summarizing meeting** to stop.

### Expected Signals

- Step 2: the row description reads **Runs entirely on this Mac. Uses downloaded Gemma 4 models and supports meeting and document text.** and the menu lists **Gemma 4 E2B** and **Gemma 4 E4B**.
- Step 3: the **Model** menu reads **Gemma 4 E2B**.
- Step 5: the notes area shows only `On-device check`.
- Step 6: the spinner appears.
- Step 7: the notes show a generated summary with several sections instead of only the single line.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.
- FAIL when the **Gemma 4 (on-device)** option is missing, the **Model** menu lists no downloaded Gemma 4 model, the run leaves only `On-device check` or an error alert appears.

### Failure Triage

1. Open **Models** and check that the **Gemma 4 E2B** card has no **Download** button.
2. Choose **Gemma 4 E2B** again in the **Model** row and re-summarize once.
3. Restart Muesli and check that the **Model** row still shows the chosen model.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no general-purpose Gemma 4 model is downloaded.
- Undo: Set the **Model** value back to the noted Gemma value, then set **Summary backend** back to the noted value. Delete the fixture meeting.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/on-device-summary-model.md`](../../feature-catalog/summaries-and-templates/on-device-summary-model.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-111
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/on-device-summary-model.md`
