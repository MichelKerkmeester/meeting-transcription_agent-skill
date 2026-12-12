---
title: "MUE-054 -- Follow-up meeting"
description: "This scenario checks Follow-up meeting for MUE-054: a finished meeting starts a linked follow-up meeting that carries its title and leaves the earlier meeting intact."
version: 1.0.0.0
---

# MUE-054 -- Follow-up meeting

---

## 1. OVERVIEW

This scenario checks the **Start a follow-up** action on a finished meeting. It matters because the follow-up must be a new meeting linked to the earlier one, never a replacement for it. The earlier notes reach the follow-up summary only when the earlier meeting has generated notes, so this scenario does not depend on a summary backend.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A fixture recording of the Lantern Orchard script exists and its meeting is finished.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- No meeting is recording and no meeting is being re-transcribed.

- Feature ID: MUE-054
- Feature Name: Follow-up meeting
- Scenario Objective: A follow-up started from a finished meeting becomes a new meeting named after the earlier one and leaves the earlier meeting and its transcript in place.
- Exact Prompt: `I want to start the next meeting from the one I finished, so the two stay connected.`

### Exact Command Sequence

1. Open Muesli, click **Meetings** in the sidebar and then click **All Meetings**.
2. Click the fixture meeting of the Lantern Orchard recording.
3. Select the title in the header, type `Lantern Orchard check-in` and press Return.
4. Press Command-K and choose **Start a follow-up**.
5. Say the first line of the fixture script aloud.
6. Click **Stop** in the header and wait until the **Notes** and **Transcript** switch is shown.
7. Click **Meetings** in the sidebar and point at the arrow icon on the first row.
8. Open the earlier meeting, click **Transcript** and check the text.

### Expected Signals

- Step 3: the header title reads `Lantern Orchard check-in`.
- Step 4: a new meeting opens with the title `Follow-up: Lantern Orchard check-in` and its header shows **Preparing** or a running timer.
- Step 5: the header shows a red dot beside a running timer and the **Stop** control is shown.
- Step 6: the **Processing** tag is gone and the **Notes** and **Transcript** switch is shown.
- Step 7: the first row carries an arrow icon whose tooltip reads **Follow-up meeting** and the earlier meeting is still in the list.
- Step 8: the transcript still holds the words of the first recording and the header still shows its duration.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a new meeting named after the earlier one records at once, is marked **Follow-up meeting** in the list and the earlier meeting keeps its transcript.
- FAIL when no second meeting appears, its title does not carry the earlier title, the new row carries no **Follow-up meeting** marker or the earlier transcript changed.

### Failure Triage

1. Check that the Command-K panel of the earlier meeting still lists **Resume recording**, which means it is finished.
2. Start the follow-up from the chevron menu again and watch for an alert about the meeting.
3. Check **Microphone** and **System Audio** in **Permissions** if the header of the new meeting never shows a running timer.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the earlier meeting is not finished and offers no **Start a follow-up**.
- Undo: type the old title of the earlier meeting back if you changed it, then open each fixture meeting, press Command-K, choose **Delete meeting…** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/follow-up-meeting.md`](../../feature-catalog/meeting-recording/follow-up-meeting.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-054
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/follow-up-meeting.md`
