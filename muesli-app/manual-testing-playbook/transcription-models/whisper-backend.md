---
title: "MUE-024 -- Whisper speech backend"
description: "This scenario checks Whisper speech backend for MUE-024: a Whisper variant is installed for meeting transcripts and writes the fixture product name as one word."
version: 1.0.0.0
---

# MUE-024 -- Whisper speech backend

---

## 1. OVERVIEW

This scenario checks that a Whisper variant installs and becomes the model that writes a meeting transcript. A dictionary word is added before the meeting, and a meeting transcript does not get the dictionary correction that dictation gets, so the word only helps if Whisper sees it while it decodes. The hint has no screen of its own, so the run judges it by the spelling of that name in the transcript.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission, model-download

Preconditions:
- Muesli finished its first-run setup and is open.
- Muesli holds the Microphone permission. Grant System Audio Recording too if Muesli asks for it when the meeting starts.
- Whisper Small Multilingual is not downloaded on this Mac.
- Live captions are off. In Settings → **Meetings** the **Live transcript model** row reads **Off**.
- The Mac has a working internet connection and about 250 MB of free disk space.
- No dictionary word is spelled `Velmoor`.

- Feature ID: MUE-024
- Feature Name: Whisper speech backend
- Scenario Objective: A meeting recorded with **Whisper Small Multilingual** as its final model returns a transcript that writes `Velmoor` as one word.
- Exact Prompt: `I want to record a short meeting with Whisper and see that it writes our product name the way my dictionary spells it.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Choose **Whisper Small Multilingual** in the **Variant** menu of the **Whisper** card.
3. Click **Download** and wait until the badge reads **Downloaded**.
4. Open **Settings**, click **Meetings**, note the model in **Final transcript** and set that row to **Whisper Small Multilingual**.
5. Click **Dictionary** in the sidebar, click **Add new**, type `Velmoor` into the **Word** field and click the button whose help text reads **Add word**.
6. Click **Meetings** in the sidebar, press Command-K and read the **New meeting** row with its Command-N key cap. Then press Escape and press Command-N.
7. Read the fixture script aloud at a normal pace and click **Stop**.
8. Wait until the meeting finishes, click **Transcript** and read the text.

### Expected Signals

- Step 2: the card shows the **Whisper Small Multilingual** size and description. A **Language** menu sits under **Variant**.
- Step 3: a progress bar runs under the card and the badge then reads **Downloaded**.
- Step 4: the **Final transcript** row shows **Whisper Small Multilingual**.
- Step 5: a row with `Velmoor` appears in the word list.
- Step 6: the panel lists **New meeting** with a Command-N key cap and closes after Escape. After Command-N the new meeting opens with a red dot and a running timer. A **Stop** button sits next to it.
- Step 7: the timer and the **Stop** button give way to a status chip.
- Step 8: the **Transcript** tab holds the sentences you read and the product name is written `Velmoor`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting transcript comes from **Whisper Small Multilingual** and writes the invented product name as the one word `Velmoor`.
- FAIL when the transcript writes the product name as anything other than the single word `Velmoor`, for example `vel more`. It also fails when the meeting finishes without a transcript.

### Failure Triage

1. Check that **Settings** → **Meetings** still shows **Whisper Small Multilingual** in **Final transcript** and no live model in **Live transcript model**.
2. Check that the dictionary still holds `Velmoor` and add the word again if the row is gone.
3. If the notes stay empty, the summary backend is unavailable. Only the transcript matters here.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Muesli has no Microphone permission, so the meeting records no audio.
- Undo: delete the meeting this run recorded and any export file it produced. Delete the dictionary word `Velmoor` and set **Final transcript** back to the model you noted in step 4. Then choose **Whisper Small Multilingual** in **Variant**, click the trash button and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/whisper-backend.md`](../../feature-catalog/transcription-models/whisper-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-024
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/whisper-backend.md`
