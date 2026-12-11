---
title: "MUE-073 -- Scheduled meeting reminders"
description: "This scenario checks Scheduled meeting reminders for MUE-073: a reminder panel appears before the fixture calendar meeting starts and offers the three join actions."
version: 1.0.0.0
---

# MUE-073 -- Scheduled meeting reminders

---

## 1. OVERVIEW

This scenario checks that a calendar meeting with a join link raises a reminder panel before the meeting starts, at the lead time chosen in Settings. The reminder is how muesli tells a person that a meeting is close, so a missed panel leaves a meeting unseen until its start.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open.
- Calendar access is granted, so muesli can read the calendar that holds the fixture event.
- On the **Meetings** pane, **Scheduled meetings** is on.
- **Auto-record calendar meetings** is off.
- **Default action** reads **Join & Transcribe**.
- No meeting recording is running and no other calendar event starts in the next ten minutes.

- Feature ID: MUE-073
- Feature Name: Scheduled meeting reminders
- Scenario Objective: A panel titled **Upcoming meeting** appears before the fixture event starts once **Reminder timing** is set to `3 minutes before`.
- Exact Prompt: `I want muesli to remind me a few minutes before a calendar meeting starts.`

### Exact Command Sequence

1. Open **Settings…** from the muesli menu and click **Meetings** in the settings section picker.
2. Under **Meeting Notifications**, read **Reminder timing** and note the value. It reads **At start** on a fresh install.
3. Set **Reminder timing** to `3 minutes before`.
4. In Calendar, create the fixture calendar event with a start five minutes from now, a length of 15 minutes and the link in the location field.
5. Click **Meetings** in the sidebar and find the card for that event in the **Today** band.
6. Leave muesli in the background and watch the top right corner of the screen for three minutes.

### Expected Signals

- Step 3: **Reminder timing** now reads `3 minutes before`.
- Step 5: the **Today** band shows a card for `Lantern Orchard check-in` with its time range.
- Step 6: a dark panel appears with the title **Upcoming meeting** and, under it, a second line holding the event title and the minutes left. A green button on the panel reads **Join & Transcribe** with a chevron beside it, and with the pointer away from the panel it leaves by itself after about 15 seconds.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the panel titled **Upcoming meeting** appears one to three minutes before the event start and its green button reads **Join & Transcribe**.
- FAIL when no panel appears before the event start, or the panel that appears does not carry a green button reading **Join & Transcribe**.

### Failure Triage

1. Check the fixture event in Calendar and confirm the link sits in its location field. An event with no join link is never reminded about.
2. Check that **Scheduled meetings** still reads on and that **Auto-record calendar meetings** is off. With auto-record on, muesli still reminds before the event and also starts a recording once the event has started, which this scenario does not want.
3. Quit and reopen muesli and wait for the next calendar check. A check that ran while the event was still outside the window does not consume the reminder.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Calendar access is granted to muesli.
- Undo: set **Reminder timing** back to the value noted in step 2, then delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/scheduled-meeting-notifications.md`](../../feature-catalog/meeting-detection/scheduled-meeting-notifications.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-073
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/scheduled-meeting-notifications.md`
