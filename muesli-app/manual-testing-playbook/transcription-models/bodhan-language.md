---
title: "MUE-036 -- Bodhan language"
description: "This scenario checks Bodhan language for MUE-036: the language row offers only the languages the selected Bodhan model can decode and keeps the choice across models."
version: 1.0.0.0
---

# MUE-036 -- Bodhan language

---

## 1. OVERVIEW

This scenario checks that the Bodhan language control follows the selected Bodhan model and that a core model hides the languages it cannot decode. It also checks that the chosen language survives a model change. A wrong menu would send audio to a language the model never learned, so the two languages only the flex model carries make the difference visible.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open.
- **Provider** in **Settings** → **Dictations** → **Speech Recognition** is **Local**.
- The variant shown in the **Bodhan Core** card and the variant shown in the **Bodhan Flex** card are downloaded and no download is running.
- The dictation model is not a Bodhan model, so the **Bodhan Core** card offers **Set Active**.

- Feature ID: MUE-036
- Feature Name: Bodhan language
- Scenario Objective: The **Bodhan language** row offers only the languages of the active Bodhan model and keeps **Tamil** across a model change.
- Exact Prompt: `I want the language menu to match the Bodhan model I picked and to keep my choice when I switch models.`

### Exact Command Sequence

1. Open **Models**, keep the **Dictation** category selected and note which card shows **Active**.
2. Click **Set Active** on the **Bodhan Core** card.
3. Open **Settings**, choose **Dictations** and note the values in the **Dictation model** and **Bodhan language** rows.
4. Open **Bodhan language** and choose **Tamil**.
5. Open **Models** and click **Set Active** on the **Bodhan Flex** card.
6. Open **Settings**, choose **Dictations** and open **Bodhan language**.
7. Choose **Chhattisgarhi**.

### Expected Signals

- Step 2: the **Bodhan Core** card shows **Active**.
- Step 3: a **Bodhan language** row appears and its menu lists **Auto-detect**, **Hindi** and **Tamil**. It does not list **Chhattisgarhi** or **Haryanvi**.
- Step 4: the row shows **Tamil**.
- Step 5: the **Bodhan Flex** card shows **Active**.
- Step 6: a **Bodhan output** row appears in **Speech Recognition**, the **Bodhan language** row still shows **Tamil** and its menu now lists **Chhattisgarhi** and **Haryanvi**.
- Step 7: the row shows **Chhattisgarhi**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Bodhan language** row lists no **Chhattisgarhi** or **Haryanvi** for **Bodhan Core**, keeps **Tamil** when **Bodhan Flex** becomes the dictation model and offers **Chhattisgarhi** and **Haryanvi** there.
- FAIL when the row offers **Chhattisgarhi** or **Haryanvi** while **Bodhan Core** is the dictation model or **Tamil** is lost as the model changes.

### Failure Triage

1. Read the **Dictation model** row. The **Bodhan language** row follows the model named there, not the card last clicked.
2. Open the **Bodhan Core** card and read the **Precision** picker. Both entries are core models, so neither offers **Chhattisgarhi**.
3. Quit and reopen Muesli and check whether the flex model still offers **Chhattisgarhi**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Bodhan model is downloaded.
- Undo: first set **Bodhan language** in **Settings** → **Dictations** → **Speech Recognition** back to the value you noted in step 3, while a Bodhan model is still the dictation model. Then on **Models** click **Set Active** on the card you noted in step 1.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/bodhan-language.md`](../../feature-catalog/transcription-models/bodhan-language.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-036
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/bodhan-language.md`
