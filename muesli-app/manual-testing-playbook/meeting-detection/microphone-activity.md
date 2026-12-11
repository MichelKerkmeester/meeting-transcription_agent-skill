---
title: "MUE-062 -- Microphone activity detection"
description: "This scenario checks Microphone activity detection for MUE-062: a microphone in use by another app becomes a detected meeting only with a near calendar event."
version: 1.0.0.0
---

# MUE-062 -- Microphone activity detection

---

## 1. OVERVIEW

This scenario checks the microphone signal on its own and then with a second signal. Speaking into another app is not a meeting by itself, so no card may appear. The same microphone activity is enough once a calendar event is about to start.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on and **Auto-record calendar meetings** is switched off.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Calendars**.
- The fixture calendar event `Lantern Orchard check-in` exists, starts six minutes from now and lasts 15 minutes.
- The **Today** band on the **Meetings** page shows a card for the fixture event.
- Voice Memos can record. No browser has a meeting page in front.
- The camera is idle and no meeting app is running.
- No card is on screen when you start.

- Feature ID: MUE-062
- Feature Name: Microphone activity detection
- Scenario Objective: A microphone that runs alone stays quiet and the same microphone activity with a calendar event about to start produces the detected meeting card.
- Exact Prompt: `I talk in another app and I want muesli to tell me when that talk is a meeting.`

### Exact Command Sequence

1. Open Voice Memos.
2. Start a new audio recording in Voice Memos.
3. Read part A of the fixture script aloud.
4. Watch the top right corner of the screen for 30 seconds.
5. Keep the recording running and wait until the fixture event starts in less than five minutes.
6. Watch the top right corner of the screen for 30 seconds.

### Expected Signals

- Step 4: no card appears while the microphone runs alone.
- Step 6: a card appears near the top right with **Meeting detected** and a **Start Transcribing** button.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no card appears while only the microphone runs and a card appears once the fixture event is less than five minutes away.
- FAIL when a card appears while the microphone runs alone or no card appears after the event comes within five minutes.

### Failure Triage

1. Check on the **Meetings** page that the card for the fixture event still stands in the **Today** band and that its start has come within five minutes.
2. Check that Voice Memos still records with a moving level meter, so the microphone is really in use.
3. Quit and reopen muesli, then repeat steps 4 to 6 while the Voice Memos recording keeps running.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Voice Memos has no microphone permission.
- Undo: Stop the Voice Memos recording and delete it. Then delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/microphone-activity.md`](../../feature-catalog/meeting-detection/microphone-activity.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-062
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/microphone-activity.md`
