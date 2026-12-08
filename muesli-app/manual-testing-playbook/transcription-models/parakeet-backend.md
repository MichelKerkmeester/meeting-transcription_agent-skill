---
title: "MUE-023 -- Parakeet speech backend"
description: "This scenario checks Parakeet speech backend for MUE-023: the Parakeet v3 variant is installed from its card, set active and used to transcribe the fixture audio file."
version: 1.0.0.0
---

# MUE-023 -- Parakeet speech backend

---

## 1. OVERVIEW

This scenario checks that the **Parakeet Family** card chooses a variant, installs it and makes it the dictation model. It then runs the installed variant over the fixture audio file to see the spoken words come back. The run also reads the **Language** menu on the card, which is where the writing script is filtered.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- Parakeet Unified is the active dictation model and it is downloaded.
- Parakeet v3 is not downloaded on this Mac.
- The fixture audio file is recorded and saved in your home folder as `fixture-audio.m4a`.
- The Mac has a working internet connection and about 450 MB of free disk space.
- No meeting retranscription and no dictation is running.

- Feature ID: MUE-023
- Feature Name: Parakeet speech backend
- Scenario Objective: The Parakeet v3 variant installs from the **Parakeet Family** card, becomes the active model with **English** as its language and transcribes the fixture audio file.
- Exact Prompt: `I want to install a Parakeet variant, make it my dictation model and check that it transcribes my audio file.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Open the **Variant** menu on the **Parakeet Family** card and choose **Parakeet v3**.
3. Open the **Language** menu on the same card, note the choice it holds and choose **English**.
4. Click **Download** and wait until the badge changes.
5. Click **Set Active**.
6. Run `muesli-cli transcribe ~/fixture-audio.m4a --model parakeet-v3 --format json`.

### Expected Signals

- Step 2: the card shows the **Parakeet v3** size and description. A **Language** menu appears under **Variant**.
- Step 3: the **Language** menu lists **Auto-detect**, **English** and further languages. After the choice the card reads **English**.
- Step 4: a progress bar runs under the card, then the badge reads **Downloaded**.
- Step 5: the badge reads **Active** and the **Set Active** button is gone.
- Step 6: the command exits with status 0 and its JSON shows `"model" : "parakeet-v3"` with a transcript that holds words from the script.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card installs **Parakeet v3**, shows it as **Active** with **English** and the command returns a transcript through `parakeet-v3`.
- FAIL when the variant cannot be chosen or **Set Active** leaves another model active. It also fails when the command returns an error or an empty transcript.

### Failure Triage

1. Check that **Variant** still reads **Parakeet v3** and the badge reads **Active**.
2. Play the fixture audio file and check that it holds audible speech.
3. Run the command again and read the message under `error` in its JSON.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example there is no fixture audio file at `~/fixture-audio.m4a`.
- Undo: with **Parakeet v3** still chosen in **Variant**, set **Language** back to the choice you noted. Then choose **Parakeet Unified** in **Variant** and click **Set Active**. Then choose **Parakeet v3** again, click the trash button and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/parakeet-backend.md`](../../feature-catalog/transcription-models/parakeet-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-023
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/parakeet-backend.md`
