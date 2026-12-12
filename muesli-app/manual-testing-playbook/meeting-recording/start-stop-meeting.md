---
title: "MUE-037 -- Start and stop a meeting recording"
description: "This scenario checks Start and stop a meeting recording for MUE-037: a meeting started from the menu bar records and stops into a saved transcript."
version: 1.0.0.0
---

# MUE-037 -- Start and stop a meeting recording

---

## 1. OVERVIEW

This scenario checks that a meeting recording starts from the menu bar, keeps running while you speak and stops into a saved meeting with a transcript. It is the baseline that the other meeting recording scenarios build on.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open, and onboarding is complete.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-037
- Feature Name: Start and stop a meeting recording
- Scenario Objective: The menu bar starts the meeting, the header shows the running controls, **Stop** saves the meeting and its **Transcript** holds the spoken words.
- Exact Prompt: `I want to start a meeting recording from the menu bar and stop it when the meeting is over.`

### Exact Command Sequence

1. Open the menu bar icon and choose **Start Meeting Recording**.
2. Wait for the muesli window to open on the new meeting.
3. Read the fixture script aloud at a normal pace.
4. Click **Stop** in the meeting header.
5. Click **Meetings** in the sidebar and find the new row at the top of the list.
6. Click the new row and click **Transcript**.

### Expected Signals

- Step 2: the muesli window opens on the new meeting and the header shows the coral **Recording** tag and **Stop**.
- Step 4: the header shows an amber **Processing** tag in place of the **Recording** tag and **Stop** once capture stops.
- Step 5: the row at the top of the list shows the time it started and a duration, and its **Processing** badge goes away within a few seconds.
- Step 6: the transcript lists the words you read.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting starts from the menu bar, records while you read and stops into a meeting whose **Transcript** holds the words you spoke.
- FAIL when no meeting starts, the header never shows **Stop** while you read, or the stopped meeting has no transcript of your words.

### Failure Triage

1. Check that a meeting transcription model is selected, because a meeting does not start without one.
2. Check that no other meeting records, because a second start is ignored.
3. Check that Microphone access is granted, then restart muesli after granting it.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: open **Meetings**, move the pointer over the new row, click the trash control whose help text reads **Delete meeting** and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/start-stop-meeting.md`](../../feature-catalog/meeting-recording/start-stop-meeting.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-037
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/start-stop-meeting.md`
