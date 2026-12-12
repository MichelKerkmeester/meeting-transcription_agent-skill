---
title: "MUE-041 -- Live transcript"
description: "This scenario checks Live transcript for MUE-041: the Live tab fills with captions and the dictionary correction shows in them."
version: 1.0.0.0
---

# MUE-041 -- Live transcript

---

## 1. OVERVIEW

This scenario checks that the **Live** tab fills with captions while a meeting records and that the dictionary correction for the fixture product shows in those captions. The correction is only visible when the model hears the product incorrectly, so the same sentence in the saved transcript decides the result.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- The dictionary holds an entry that matches `vel more` and replaces it with `Velmoor`. Add it with **Add new** in **Dictionary** before step 1 when it is missing.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-041
- Feature Name: Live transcript
- Scenario Objective: The **Live** tab shows captions while speech arrives, its copy control confirms and the dictionary spelling appears in the live captions and the saved transcript.
- Exact Prompt: `I want to watch the live captions during a meeting and see my dictionary spelling in them.`

### Exact Command Sequence

1. Click **Dictionary** in the sidebar and check that the `vel more` row replaces it with `Velmoor`.
2. Open the menu bar icon and choose **Start Meeting Recording**.
3. Read the opening lines of the fixture script aloud.
4. Click **Live** in the meeting header.
5. Drag the right edge of the meeting window to the right until the window nearly fills the screen, then read the meeting header.
6. Drag the right edge of the window to the left until the content narrows, then read the header again.
7. Read the rest of the fixture script and watch the live pane.
8. Click **Copy** at the top right of the live pane.
9. Click **Stop** in the meeting header.
10. Wait for the meeting to finish, then click **Transcript**.

### Expected Signals

- Step 1: the dictionary row shows `vel more` on the left and `Velmoor` on the right.
- Step 3: the meeting header shows the coral **Recording** tag and **Stop**.
- Step 4: the **Live** tab shows caption bubbles with a speaker. Solid bubbles also show a time. A dashed bubble is the model's unfinished text and has no time.
- Step 5: the notes and the live transcript sit side by side and the **Notes** and **Live** tabs are gone from the header.
- Step 6: the two panes give way to the **Notes** and **Live** tabs again, with one pane at a time.
- Step 7: a new bubble appears after each spoken sentence.
- Step 8: **Copy** changes to **Copied**.
- Step 10: the transcript holds the same sentences.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Live** tab fills with captions while you speak, **Copy** confirms and every product mention in a solid bubble and in the saved transcript reads `Velmoor`.
- FAIL when the **Live** tab stays empty, a solid caption reads `vel more` while the dictionary holds that correction, or the solid captions and the saved transcript spell the product differently. A dashed bubble may still read `vel more`.

### Failure Triage

1. Wait for the next transcribed chunk before judging an empty tab, because captions arrive per chunk.
2. Check that the dictionary entry still matches `vel more` and replaces it with `Velmoor`.
3. Compare the same sentence in **Transcript**, which separates a live view problem from a dictionary problem.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded so the meeting never starts.
- Undo: open **Dictionary**, select the `vel more` row with its checkbox, click **Delete** and confirm. Then open **Meetings** and delete the fixture meeting row.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/live-transcript.md`](../../feature-catalog/meeting-recording/live-transcript.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-041
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/live-transcript.md`
