---
title: "MUE-051 -- Import an audio file"
description: "This scenario checks Import an audio file for MUE-051: an audio file chosen from the meeting browser becomes a meeting with a transcript and a saved recording, and the dictionary spelling is applied to the transcript."
version: 1.0.0.0
---

# MUE-051 -- Import an audio file

---

## 1. OVERVIEW

This scenario checks that an audio file chosen from the action panel becomes a meeting with a transcript and a saved recording. It also checks the fork's dictionary change: a dictionary entry is applied to the imported transcript as well as sent to the model as a hint. The title and notes depend on the meeting summary backend, so the verdict is about the transcript and the recording.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- A fixture audio file of the fixture script exists in a folder you choose and plays with speech.
- No meeting is recording and no model download is running.
- The Dictionary has no entry for `vel more` and no entry that replaces `Velmoor`.

- Feature ID: MUE-051
- Feature Name: Import an audio file
- Scenario Objective: An imported audio file becomes a meeting whose transcript uses the dictionary spelling of the fixture product.
- Exact Prompt: `I want to import an audio recording and have my dictionary spelling applied to its transcript.`

### Exact Command Sequence

1. Click **Dictionary** in the sidebar.
2. Click **Add new**.
3. Type `vel more` in **Word**, type `Velmoor` in **Replace with** and click the tick button whose help text reads **Add word**.
4. Click **Meetings** in the sidebar.
5. Press Command-K and choose **Import audio file…**.
6. In the panel titled **Import Audio File for Transcription**, choose the fixture audio file and click Open.
7. Wait for the new meeting to open, then click **Transcript**.
8. Find the product name in the transcript.

### Expected Signals

- Step 2: a row of empty fields appears above the word list.
- Step 3: a new row shows `vel more` under **Word** and `Velmoor` under **Replace with**.
- Step 5: the action panel lists **Import audio file…**.
- Step 6: the panel closes and the **Meetings** page shows a **Preparing transcription** banner.
- Step 7: a new meeting opens with the fixture script in its transcript, an audio player under the title and **Transcript** selected.
- Step 8: the transcript reads `Velmoor` and contains no `vel more`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the transcript of the imported meeting spells the product `Velmoor` and never shows `vel more`.
- FAIL when the transcript still shows `vel more` after the dictionary entry was added, or the import ends with an **Import Failed** alert instead of a meeting.

### Failure Triage

1. Check that the dictionary row still shows `vel more` under **Word** and `Velmoor` under **Replace with**.
2. Check that the audio file plays the word Velmoor and that its format is m4a, mp4, wav or mp3.
3. Check that the meeting is **Completed** and that the **Transcript** view is selected.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture audio file is ready in a supported format.
- Undo: click the trash button whose help text reads **Delete word** in the `vel more` row. Then open the imported meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/audio-file-import.md`](../../feature-catalog/meeting-recording/audio-file-import.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-051
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/audio-file-import.md`
