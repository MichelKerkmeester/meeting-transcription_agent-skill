---
title: "MUE-074 -- Calendar auto-record"
description: "This scenario checks Calendar auto-record for MUE-074: turning the switch on starts a recording for a fixture calendar meeting that already began."
version: 1.0.0.0
---

# MUE-074 -- Calendar auto-record

---

## 1. OVERVIEW

This scenario checks that **Auto-record calendar meetings** starts a meeting recording for a calendar event with a join link. The event is set to begin three minutes before the switch is turned on, because muesli still acts on an event up to ten minutes after its start, so a recording proves that late window works.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, model-download, permission, recording

Preconditions:
- Muesli is installed and open.
- Calendar access is granted, so muesli can read the calendar that holds the fixture event.
- A meeting transcription model is downloaded and the **Final transcript** row in the **Transcription** section on the **Meetings** pane names a model instead of **No downloaded models**.
- Microphone access is granted to muesli.
- No browser call or meeting app is running and no meeting recording is running.
- Any post-meeting hook or automatic export you have configured stays as it is and also acts on this recording.

- Feature ID: MUE-074
- Feature Name: Calendar auto-record
- Scenario Objective: Turning on **Auto-record calendar meetings** starts a meeting recording for the fixture event that began three minutes earlier, with no confirmation panel in the way.
- Exact Prompt: `I want muesli to start recording a calendar meeting by itself even when I open the app a few minutes late.`

### Exact Command Sequence

1. Open **Settings…** from the muesli menu and click **Meetings** in the settings section picker.
2. Read the **Auto-record calendar meetings** switch under **Recording** and note the value. It is off on a fresh install.
3. In Calendar, create the fixture calendar event with a start three minutes ago, a length of 15 minutes and the link in the location field.
4. Turn **Auto-record calendar meetings** on.
5. Wait up to a minute, then open the muesli menu from the menu bar.
6. Click **Meetings** in the sidebar and look at the top of the page.
7. Run `muesli-cli meetings list --limit 5`.

### Expected Signals

- Step 4: the switch turns on and no panel asks for confirmation.
- Step 5: the menu offers **Pause Meeting Recording** and **Stop Meeting Recording** in place of **Start Meeting Recording**, and a recording indicator is visible on screen.
- Step 6: a banner above the meeting list shows the title `Lantern Orchard check-in` with an **Open Notes** button and a **Pause** button.
- Step 7: the command exits 0 and its `data` holds a row whose `title` reads `Lantern Orchard check-in`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a recording starts within a minute for an event that began three minutes earlier and the calendar title reaches the meeting list.
- FAIL when no recording starts and no panel appears within two minutes for an event that began three minutes earlier. A panel titled **Confirm transcription** or **Meeting already active** means muesli saw a call or could not rule one out, so record `SKIP` with that blocker.

### Failure Triage

1. Check the fixture event in Calendar. Its location field must still hold the link and its end time must still be ahead, because an event with no link or no time left is never recorded.
2. Check the **Transcription** section on the **Meetings** pane. When no model is ready, a recording attempt shows an alert titled **Meeting failed to start**.
3. Check that no call app and no browser tab with a call is running. A running call makes muesli ask first with a panel titled **Meeting already active**, and a refused power read makes it ask with **Confirm transcription**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: set **Auto-record calendar meetings** back to the value noted in step 2. Open the muesli menu and click **Stop Meeting Recording**. When the meeting has finished processing, open it on the **Meetings** page, press Command-K, choose **Delete meeting…** and confirm with **Delete**. Then delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/calendar-auto-record.md`](../../feature-catalog/meeting-detection/calendar-auto-record.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-074
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/calendar-auto-record.md`
