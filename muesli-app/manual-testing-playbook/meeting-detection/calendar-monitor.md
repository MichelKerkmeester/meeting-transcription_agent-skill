---
title: "MUE-069 -- Calendar monitoring"
description: "This scenario checks Calendar monitoring for MUE-069: an event created, renamed or deleted in Apple Calendar reaches the meeting list without a restart"
version: 1.0.0.0
---

# MUE-069 -- Calendar monitoring

---

## 1. OVERVIEW

This scenario checks that muesli follows changes in Apple Calendar while it stays open. The same monitor supplies the meeting titles and the saved participants of a calendar-linked recording, so a stale read shows up as a wrong title. Participants come from the same events and the fixture event has no invitees, so this run does not cover them.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open.
- muesli holds Calendar access, shown as **Granted** in the **Calendar access** row of the **Calendars** section in the **Meetings** pane.
- Every calendar is included in the **Calendars** section.
- Apple Calendar is open.
- No event titled `Lantern Orchard check-in` exists today.
- No meeting is recording.

- Feature ID: MUE-069
- Feature Name: Calendar monitoring
- Scenario Objective: An event created, renamed and deleted in Apple Calendar appears, changes and leaves the upcoming list while muesli stays open.
- Exact Prompt: `I want to see a meeting I just added to my calendar in muesli without restarting it.`

### Exact Command Sequence

1. In Muesli, click **Meetings** in the sidebar.
2. In Apple Calendar, create the fixture calendar event `Lantern Orchard check-in` starting five minutes from now with `https://meet.google.com/abc-defg-hij` in the location field.
3. Return to Muesli without quitting it and wait a minute.
4. In Apple Calendar, change the title of that event to `Lantern Orchard check-in moved`.
5. Return to Muesli and wait a minute.
6. In Apple Calendar, delete the event.
7. Return to Muesli and wait a minute.

### Expected Signals

- Step 3, with fewer than five events before the fixture event in the window, since **Coming Up** draws at most five rows: a **Coming Up** section appears on the **Meetings** page with a row for `Lantern Orchard check-in` and its time range.
- Step 5: that row now reads `Lantern Orchard check-in moved`.
- Step 7: the row is gone and the **Coming Up** section is gone too when no other event is due.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the new event shows in **Coming Up**, its new title replaces the old one and the row leaves after the delete, all without a restart.
- FAIL when the event never shows in **Coming Up** or an old title or a deleted event stays on the page after a minute.

### Failure Triage

1. Click **Meetings** again to draw the page afresh, then check the **Calendars** section lists the calendar that holds the event.
2. Check the **Calendar access** row reads **Granted** and confirm in System Settings that the switch for muesli is on.
3. Wait one more minute, since the app also refreshes the list on its own timer.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Calendar access is not granted to muesli.
- Undo: delete the `Lantern Orchard check-in` event in Apple Calendar if it is still there.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/calendar-monitor.md`](../../feature-catalog/meeting-detection/calendar-monitor.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-069
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/calendar-monitor.md`
