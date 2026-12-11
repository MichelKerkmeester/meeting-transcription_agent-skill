---
title: "MUE-061 -- Camera activity detection"
description: "This scenario checks Camera activity detection for MUE-061: a running camera turns a near calendar event into a detected meeting."
version: 1.0.0.0
---

# MUE-061 -- Camera activity detection

---

## 1. OVERVIEW

This scenario checks that the camera is one signal among several. A calendar event that starts in a few minutes is not a meeting on its own. Once the camera also runs, muesli reports a detected meeting, so a quiet camera keeps the card away while a running camera brings it back.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on and **Auto-record calendar meetings** is switched off.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Calendars**.
- The fixture calendar event `Lantern Orchard check-in` exists, starts four minutes from now, lasts 15 minutes and has no invitees.
- The **Today** band on the **Meetings** page shows a card for that event.
- Photo Booth is closed. No meeting app is running. The microphone is idle.
- No card is on screen when you start.

- Feature ID: MUE-061
- Feature Name: Camera activity detection
- Scenario Objective: A running camera plus a near calendar event is reported as a detected meeting, while the same calendar event without the camera is not.
- Exact Prompt: `I want muesli to notice a video call from my camera and a near calendar event.`

### Exact Command Sequence

1. Click the muesli icon in the menu bar and choose the item that opens the main window.
2. Click **Meetings** in the sidebar.
3. Watch the top right corner of the screen for 30 seconds.
4. Open Photo Booth and keep its window in front, so the camera turns on.
5. Watch the top right corner of the screen for 30 seconds.

### Expected Signals

- Step 2: the **Today** band on the **Meetings** page shows a card for the fixture event with its time range.
- Step 3: no card appears while the calendar event is the only thing that is near.
- Step 4: the menu bar shows the camera in use and the Photo Booth preview is live.
- Step 5: a card appears near the top right with **Meeting detected** and a **Start Transcribing** button.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no card appears while only the calendar event is near and a card appears once the camera runs.
- FAIL when a card appears before the camera is on or no card appears within 30 seconds after the camera turns on.

### Failure Triage

1. Check that the card for the fixture event still stands in the **Today** band and that its start is less than five minutes away.
2. Check that Photo Booth holds the camera with a live preview and that the microphone stays idle.
3. Quit FaceTime, Zoom, Teams and other meeting apps, then quit and reopen muesli and repeat steps 2 to 5.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no camera is attached to the Mac.
- Undo: Close Photo Booth and delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/camera-activity.md`](../../feature-catalog/meeting-detection/camera-activity.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-061
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/camera-activity.md`
