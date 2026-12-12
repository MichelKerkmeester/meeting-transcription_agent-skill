---
title: "MUE-017 -- Hosted dictation fallback"
description: "This scenario checks Hosted dictation fallback for MUE-017: a hosted take without network access still produces text from the local fallback model."
version: 1.0.0.0
---

# MUE-017 -- Hosted dictation fallback

---

## 1. OVERVIEW

This scenario checks that a hosted dictation whose request fails is transcribed again with a downloaded local model instead of losing the take. The run takes the network away for one dictation and restores it afterwards. The model that produced the text is not named on screen, so the check is the text itself.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key, model-download, permission

Preconditions:
- Muesli is installed and open.
- The **Provider** row in the **Dictations** pane of **Settings** is set to **OpenRouter** with a connected paid key and a transcription model chosen.
- A local model listed in the **Fallback model** menu is downloaded and selected there.
- Microphone and Accessibility are granted to muesli in System Settings.
- The **Privacy** switch on the **Timeline** page is off.
- Wi-Fi is on when you start.

- Feature ID: MUE-017
- Feature Name: Hosted dictation fallback
- Scenario Objective: With Wi-Fi off, a hosted take is transcribed by the local fallback model and the words reach TextEdit and the history.
- Exact Prompt: `I want my dictation to still come through when the online service cannot be reached.`

### Exact Command Sequence

1. Open **Settings** in the sidebar and choose the **Dictations** pane.
2. Read the **Speech Recognition** section and look at the model row under **Provider**.
3. Switch Wi-Fi off from the menu bar of macOS.
4. Open TextEdit, click in the document, start a dictation with your dictation shortcut, read aloud the fixture line about the Kestrelite frames, then stop it.
5. Wait for the words to appear in TextEdit.
6. Switch Wi-Fi back on.
7. Open **Dictations** in the sidebar.

### Expected Signals

- Step 2: the model row is titled **Fallback model** and its description reads **Used automatically if OpenRouter transcription fails.**
- Step 4: no text is typed into TextEdit while you speak.
- Step 5: the words you read appear in TextEdit within a few seconds and no **Dictation failed. Your recording is saved.** alert shows.
- Step 7: a new row sits under **TODAY** with the words you read.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the spoken words appear in TextEdit while Wi-Fi is off and the history gains the row.
- FAIL when the take ends with no text and the **Dictation failed. Your recording is saved.** alert shows even though **Fallback model** names a downloaded model.

### Failure Triage

1. Check the **Fallback model** row still names a model and does not read **No compatible model installed**.
2. Repeat once with Wi-Fi switched off before the dictation starts.
3. Set **Provider** to **Local** and dictate once to check that the local model runs on its own.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenRouter key is held.
- Undo: select the test dictation in **Dictations**, press Control-X and confirm **Delete** and close the TextEdit document without saving. If you changed the **Fallback model** for the setup, choose your earlier local model again. If you switched **Provider**, set it back to its earlier value.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/hosted-dictation-fallback.md`](../../feature-catalog/dictation/hosted-dictation-fallback.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-017
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/hosted-dictation-fallback.md`
