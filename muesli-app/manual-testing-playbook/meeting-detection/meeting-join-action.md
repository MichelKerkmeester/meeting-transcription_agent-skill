---
title: "MUE-075 -- Default join action"
description: "This scenario checks Default join action for MUE-075: the chosen action arms the main button on the Coming Up row and the other two stay in its chevron menu."
version: 1.0.0.0
---

# MUE-075 -- Default join action

---

## 1. OVERVIEW

This scenario checks that the **Default action** setting decides which of the three meeting actions the **Coming Up** row arms on its main button and that the other two stay in the chevron menu. A person who joins calls in another client needs **Transcribe Only** to record without opening a browser, so a button that still joins is a wasted click and a stray browser window.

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
- Scenario Objective: After **Default action** is set to **Transcribe Only**, the **Coming Up** row arms **Transcribe Only** on its main button, keeps the other two actions in its chevron menu and starts a recording without opening a browser.
- Exact Prompt: `I join my calls in another app and I want the green button in muesli to record without opening a browser.`

### Exact Command Sequence

1. Open **Settings…** from the muesli menu and click **Meetings** in the settings section picker.
2. Under **Meeting Notifications**, read **Default action** and note its value. It reads **Join & Transcribe**.
3. Set **Default action** to **Transcribe Only**.
4. In Calendar, create the fixture calendar event with a start five minutes from now, a length of 15 minutes and the link in the location field.
5. Click **Meetings** in the sidebar and find the event row under **Coming Up**.
6. Click the small arrow at the right end of that row's green button.
7. Press Escape to close the menu.
8. Click the green main button on that row.

### Expected Signals

- Step 3: **Default action** now reads **Transcribe Only**.
- Step 5: the green main button on the row reads **Transcribe Only** with a record icon.
- Step 6: the menu lists **Join & Transcribe** and **Join Only** and nothing else.
- Step 8: a muesli window opens on the new meeting and no browser window appears, and the muesli menu then offers **Stop Meeting Recording**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the row arms **Transcribe Only**, the chevron menu keeps the other two actions and that button starts a recording without opening a browser.
- FAIL when the row does not arm **Transcribe Only** or the chevron menu is missing one of the other actions, or the click opens a browser instead of starting a recording.

### Failure Triage

1. Check the fixture event in Calendar. Without a link in its location field the event does not show in **Coming Up** at all while **Only show events with a meeting link** is on, which is the default.
2. Check that no meeting recording is running. While a recording runs, **Coming Up** hides the green button.
3. Check the **Transcription** section on the **Meetings** pane. When no model is ready, the click shows an alert titled **Meeting failed to start** instead of a recording.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: set **Default action** back to the value noted in step 2. Open the muesli menu and click **Stop Meeting Recording**. When the meeting has finished processing, open it on the **Meetings** page, click **Delete Meeting** and confirm with **Delete**. Then delete the fixture calendar event.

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
