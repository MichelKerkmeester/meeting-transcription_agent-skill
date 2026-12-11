---
title: "MUE-266 -- Granite Speech backend"
description: "This scenario checks Granite Speech backend for MUE-266: the experimental Granite Speech 4.1 model installs from its card, becomes the Final transcript model and re-transcribes the fixture recording."
version: 1.0.0.0
---

# MUE-266 -- Granite Speech backend

---

## 1. OVERVIEW

This scenario checks the "Granite Speech 4.1" card that hides inside the **Experimental** section of **Models**. It opens that section, installs the model, sets it as the **Final transcript** model and re-transcribes the fixture recording. The card, the settings row and the returned transcript are the parts a person can see.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open on macOS 15 or later.
- Parakeet Unified is the active dictation model and it is downloaded.
- The **Granite Speech 4.1** card in **Experimental** shows **Download**.
- The MLX shader library is present: `mlx.metallib` sits in `~/.cache/muesli/models/mlx-speech/`.
- **Save meeting recording** in **Settings** under **Meetings** is set to **Always**, and the fixture recording kept its audio.
- The fixture recording of the fixture script is completed in **Meetings**.
- The Mac has a working internet connection and about 4.6 GB of free disk space.
- No meeting retranscription and no dictation is running.

- Feature ID: MUE-266
- Feature Name: Granite Speech backend
- Scenario Objective: The **Granite Speech 4.1** card installs the model, the **Final transcript** menu takes it and the re-transcription returns a transcript of the fixture recording.
- Exact Prompt: `I want to try the experimental Granite model on a finished meeting and check the transcript it writes.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Scroll to **Experimental** and click its heading.
3. Click **Download** on the **Granite Speech 4.1** card and wait until the badge changes.
4. Open Settings, choose **Meetings** and pick **Granite Speech 4.1** in the **Final transcript** menu.
5. Click **Meetings** in the sidebar, open the fixture recording and click **Re-transcribe** in the meeting header.
6. Choose **Granite Speech 4.1** in the menu and click **Re-transcribe** in the dialog.
7. Watch the strip below the header and wait until it reads **Re-transcription complete**.
8. Click **Transcript** above the text and read the transcript.

### Expected Signals

- Step 2: the section opens with the **Early access** mark and shows the **Granite Speech 4.1** card with `~4.6 GB`.
- Step 3: a progress bar runs under the card and the badge then reads **Downloaded**. The first run can take several minutes.
- Step 4: the **Final transcript** row reads **Granite Speech 4.1**.
- Step 5: the **Re-transcribe** menu lists **Granite Speech 4.1**.
- Step 6: a dialog titled **Re-transcribe saved recording?** opens, the confirm closes it and the strip reads **Preparing model…** with a **Cancel** button.
- Step 7: the strip reads **Re-transcription complete** and offers **Dismiss**.
- Step 8: the transcript holds words from the fixture script.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card installs the model, the **Final transcript** row reads **Granite Speech 4.1**, the run ends with **Re-transcription complete** and the transcript holds words from the script.
- FAIL when the card cannot install the model, the **Final transcript** menu lacks it, the run ends with an error or the transcript is empty. A run that shows the shader message while `mlx.metallib` is present also fails.

### Failure Triage

1. Check that `mlx.metallib` sits in `~/.cache/muesli/models/mlx-speech/` or that `MUESLI_MLX_METALLIB` names a file. Its absence is a skip, not a failure.
2. Check **Models** for the **Granite Speech 4.1** card and its **Downloaded** badge.
3. Check the strip message. A shader message with the library present points to a library that does not match MLX 0.32.
4. Check that the fixture recording kept its audio and play it to hear speech.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example `mlx.metallib` does not sit in `~/.cache/muesli/models/mlx-speech/` and `MUESLI_MLX_METALLIB` names no file, so both MLX models refuse with the shader message.
- Undo: choose **Parakeet Unified** in the **Final transcript** menu, open **Experimental**, click the trash button on the **Granite Speech 4.1** card and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/granite-speech-backend.md`](../../feature-catalog/transcription-models/granite-speech-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-266
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/granite-speech-backend.md`
