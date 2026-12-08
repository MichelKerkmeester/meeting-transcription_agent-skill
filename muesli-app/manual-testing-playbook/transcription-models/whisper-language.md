---
title: "MUE-035 -- Whisper language"
description: "This scenario checks Whisper language for MUE-035: the language row shows for a multilingual Whisper model and pins the language it decodes."
version: 1.0.0.0
---

# MUE-035 -- Whisper language

---

## 1. OVERVIEW

This scenario checks that the Whisper language control appears only while a multilingual Whisper model is the dictation model and that it offers the languages that model can decode. It also checks that the chosen language is kept. A pinned language changes every decode, so a row that shows for the wrong model would mislead the user.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open.
- **Provider** in **Settings** → **Dictations** → **Speech Recognition** is **Local**.
- **Whisper Large Turbo Multilingual** and **Whisper Tiny English** are both downloaded from **Models** and neither download is running.
- The dictation model is not a Whisper model. The **Variant** picker of the **Whisper** card then starts on **Whisper Small Multilingual**, so its button may read **Download** until a step selects a downloaded variant.

- Feature ID: MUE-035
- Feature Name: Whisper language
- Scenario Objective: The **Whisper language** row shows only for a multilingual Whisper model, offers **Cantonese**, keeps the choice and disappears for an English-only model.
- Exact Prompt: `I want to pin the language my Whisper model decodes and see the row follow the model I pick.`

### Exact Command Sequence

1. Open **Settings**, choose **Dictations** and note the value in the **Dictation model** row.
2. Open **Models** and keep the **Dictation** category selected.
3. In the **Whisper** card, choose **Whisper Large Turbo Multilingual** in **Variant** and click **Set Active**.
4. Open **Settings**, choose **Dictations** and open **Whisper language**. Note the entry it shows.
5. Choose **Cantonese** in that row.
6. Open **Models**, choose **Whisper Tiny English** in **Variant** and click **Set Active**.
7. Open **Settings**, choose **Dictations** and look for the **Whisper language** row.

### Expected Signals

- Step 3: the **Whisper** card shows **Active** and a **Language** row appears on the card.
- Step 4: a **Whisper language** row appears under **Dictation model** and its entries include **Auto-detect** and **Cantonese**.
- Step 5: the row shows **Cantonese**.
- Step 6: the **Whisper** card shows **Active** for the English-only variant and its **Language** row is gone.
- Step 7: no **Whisper language** row is shown.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Whisper language** row appears for **Whisper Large Turbo Multilingual**, offers **Cantonese**, shows **Cantonese** after the choice and is gone once **Whisper Tiny English** is the dictation model.
- FAIL when the row is missing for **Whisper Large Turbo Multilingual** or **Cantonese** is not offered there or the row still shows after **Whisper Tiny English** becomes the dictation model.

### Failure Triage

1. Read the **Dictation model** row. The **Whisper language** row follows the model named there, not the variant shown on the **Whisper** card.
2. Check the **Variant** picker on the **Whisper** card still names the variant you activated.
3. Quit and reopen Muesli and check that **Cantonese** is still the entry the multilingual model shows.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example neither Whisper model is downloaded.
- Undo: in **Settings**, choose **Dictations** and open **Speech Recognition**. Choose the model you noted in step 1 in the **Dictation model** row, then set **Whisper language** back to the entry you noted in step 4 when that row shows.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/whisper-language.md`](../../feature-catalog/transcription-models/whisper-language.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-035
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/whisper-language.md`
