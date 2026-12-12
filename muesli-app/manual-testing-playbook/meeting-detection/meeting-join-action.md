---
title: "MUE-075 -- Default join action"
description: "This scenario checks Default join action for MUE-075: the chosen action becomes the join action on the calendar event card in the Today band, while the other two stay in the action panel."
version: 1.0.0.0
---

# MUE-075 -- Default join action

---

## 1. OVERVIEW

This scenario checks that the **Default action** setting decides which of the three meeting actions the calendar event card in the **Today** band shows and that the other two stay in the action panel behind Command-K. A person who joins calls in another client needs **Transcribe Only** to record without opening a browser, so an action that still joins is a wasted click and a stray browser window.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, model-download, permission, recording

Preconditions:
- Muesli is installed and open.
- Calendar access is granted, so muesli can read the calendar that holds the fixture event.
- A meeting transcription model is downloaded and the **Transcription** section on the **Meetings** pane names a model.
- Microphone access is granted to muesli.
- **Default action** reads **Join & Transcribe** and no meeting recording is running.

- Feature ID: MUE-075
- Feature Name: Default join action
- Scenario Objective: After **Default action** is set to **Transcribe Only**, the calendar event card in the **Today** band shows **Transcribe Only** as its action, the action panel keeps the other two actions, and Return on the selected card starts a recording without opening a browser.
- Exact Prompt: `I join my calls in another app and I want the green button in muesli to record without opening a browser.`

### Exact Command Sequence

1. Open **Settings…** from the muesli menu and click **Meetings** in the settings section picker.
2. Under **Meeting Notifications**, read **Default action** and note its value. It reads **Join & Transcribe**.
3. Set **Default action** to **Transcribe Only**.
4. In Calendar, create the fixture calendar event with a start five minutes from now, a length of 15 minutes and the link in the location field.
5. Click **Meetings** in the sidebar and click the event card in the **Today** band to select it.
6. Read the action shown on that card.
7. Press Command-K and read the actions the panel offers for that card.
8. Press Escape, then press Return.

### Expected Signals

- Step 2: the caption under the row reads **Used in notifications and on Today's upcoming meetings.** followed by the hint to choose **Transcribe Only** when joining in another browser.
- Step 3: **Default action** now reads **Transcribe Only**, and the caption keeps only its first sentence.
- Step 6: the card shows **Transcribe Only** as its action.
- Step 7: the panel lists **Join & Transcribe**, **Join Only** and **Transcribe Only** for that card, next to **Add to meetings**, **Add to folder…** and **Hide from Today**.
- Step 8: a muesli window opens on the new meeting and no browser window appears, and the muesli menu then offers **Stop Meeting Recording**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card shows **Transcribe Only**, the action panel keeps the other two actions and Return starts a recording without opening a browser.
- FAIL when the card does not show **Transcribe Only** or the action panel is missing one of the other actions, or Return opens a browser instead of starting a recording.

### Failure Triage

1. Check the fixture event in Calendar. Without a link in its location field the event does not show in the **Today** band at all while **Only show events with a meeting link** is on, which is the default.
2. Check that no meeting recording is running. While a recording runs no second one can start, so the calendar event card keeps only the part of the default that does not record: **Add to meetings** with **Transcribe Only** set, **Join Only** with a join default.
3. Check the **Transcription** section on the **Meetings** pane. When no model is ready, the click shows an alert titled **Meeting failed to start** instead of a recording.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: set **Default action** back to the value noted in step 2. Open the muesli menu and click **Stop Meeting Recording**. When the meeting has finished processing, open it on the **Meetings** page, press Command-K, choose **Delete meeting…** and confirm with **Delete**. Then delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/meeting-join-action.md`](../../feature-catalog/meeting-detection/meeting-join-action.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-075
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/meeting-join-action.md`
