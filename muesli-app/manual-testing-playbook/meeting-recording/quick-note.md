---
title: "MUE-053 -- Quick note meeting"
description: "This scenario checks the no-invite start path for MUE-053: Command-N on the Meetings list starts a meeting at once and the new row joins the list."
version: 1.0.0.0
---

# MUE-053 -- Quick note meeting

---

## 1. OVERVIEW

This scenario checks that Command-N on the **Meetings** list starts a meeting recording at once, with no calendar event and no detected meeting. It matters because this is the quickest way into a recording when a conversation starts without an invite. The reader then checks that the new meeting appears in the ordinary meeting list under the plain title `Meeting`.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- No meeting is recording and no meeting is being prepared.
- No meeting titled `Meeting` is in the library that you need to keep.

- Feature ID: MUE-053
- Feature Name: Quick note meeting
- Scenario Objective: Command-N on the **Meetings** list starts a recording at once, shows live lines as you speak and leaves one finished meeting row behind.
- Exact Prompt: `I want to start a meeting right now without an invite and see the new meeting in my list.`

### Exact Command Sequence

1. Open Muesli, click **Meetings** in the sidebar and check that the scope menu reads **All meetings**.
2. Press Command-K and check that **New meeting** carries the Command-N key cap. Press Escape, then press Command-N.
3. Click **Live**.
4. Read the first two lines of the fixture script aloud at a normal pace.
5. Click **Meetings** in the sidebar and look at the action bar along the bottom edge.
6. Double click the row titled `Meeting` in the list to open it.
7. Click **Stop** in the header.
8. Wait until the **Notes** and **Transcript** switch is shown.

### Expected Signals

- Step 2: the action panel lists **New meeting** with its Command-N key cap, then the page switches to a new meeting titled `Meeting` and its header shows **Preparing** or a running timer.
- Step 3: the **Live** view is empty and waits for sound.
- Step 4: new lines that match your voice appear in the **Live** view within a few seconds.
- Step 5: the action bar reads **Meetings** with the meeting count on its left, and the live meeting appears in the **Today** band with a **Recording** tag and a **Stop** button.
- Step 6: the meeting opens and its header shows a red dot beside a running timer.
- Step 7: the status chip reads **Processing**.
- Step 8: the **Processing** tag is gone, the **Notes** and **Transcript** switch is shown and the title in the header reads `Meeting`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a new meeting titled `Meeting` records at once after Command-N, its live lines follow your voice and the same meeting is finished after **Stop**.
- FAIL when no new meeting appears, its title is not `Meeting` or the row stays on **Processing** after **Stop**.

### Failure Triage

1. Open Settings and check the **Permissions** section for **Microphone** and **System Audio**, then grant any row that is not granted.
2. Open the meeting and check the **Live** view for lines that match what you read.
3. Stop any other recording, then press Command-N once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no downloaded transcription model is chosen under **Final transcript**.
- Undo: open the fixture meeting, press Command-K, choose **Delete meeting…** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/quick-note.md`](../../feature-catalog/meeting-recording/quick-note.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-053
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/quick-note.md`
