---
title: "MUE-072 -- Upcoming meetings window"
description: "This scenario checks Upcoming meetings window for MUE-072: an event set for tomorrow stays out of the list under Today only and appears under Three days"
version: 1.0.0.0
---

# MUE-072 -- Upcoming meetings window

---

## 1. OVERVIEW

This scenario checks that the **Upcoming meetings** choice bounds the meetings the muesli menu lists ahead of time and how far ahead reminders are checked. The window is what keeps a long calendar from making that menu endless. The run uses one fixture event set for tomorrow and puts the saved value back at the end.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open.
- muesli holds Calendar access, shown as **Granted** in the **Calendar access** row of the **Calendars** section in the **Meetings** pane.
- Every calendar is included in the **Calendars** section.
- The fixture calendar event exists with a start tomorrow and not today. Fewer than five events start earlier on that same day, because the menu draws at most five rows for a day.
- No meeting is recording.

- Feature ID: MUE-072
- Feature Name: Upcoming meetings window
- Scenario Objective: An event set for tomorrow is absent under **Today only**, appears under **Three days** and is absent again once the value returns.
- Exact Prompt: `I want to see how far ahead muesli lists my meetings and change that range.`

### Exact Command Sequence

1. In **Settings**, click **Meetings**, scroll to the **Calendars** section and read the value under **Upcoming meetings**.
2. Click the muesli icon in the menu bar and look for `Lantern Orchard check-in`.
3. Click **Settings**, then **Meetings**, open the **Upcoming meetings** popup and choose **Three days**.
4. Click the muesli icon in the menu bar.
5. Click **Settings**, then **Meetings**, open the popup again and choose the value you read in step 1.
6. Click the muesli icon in the menu bar.

### Expected Signals

- Step 1: the row reads **How far ahead to show meetings and check reminders.** and the popup shows the saved value. A new install shows **Today only** and settings carried over from an older version can show **Three days**. If it shows **Three days**, choose **Today only** first and treat that as the value you read in this step.
- Step 2: the upcoming meetings list at the top of the muesli menu holds no row for `Lantern Orchard check-in` and no **Tomorrow** header.
- Step 4: that list holds a row for `Lantern Orchard check-in` under a **Tomorrow** header with its start and end time.
- Step 6: the row for `Lantern Orchard check-in` is gone again and the popup shows the value from step 1.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the event set for tomorrow is missing from the muesli menu under **Today only**, shows under a **Tomorrow** header after choosing **Three days** and is missing again once the saved value returns.
- FAIL when the event shows under **Today only** or stays hidden under **Three days** or the popup does not keep the value you picked.

### Failure Triage

1. Check that the fixture event starts tomorrow, since the wider choices reach only so far ahead.
2. Wait one minute for the next calendar refresh and look again.
3. Check that the **Calendar access** row reads **Granted**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture event starts beyond the widest window so no choice can reach it.
- Undo: leave the value under **Upcoming meetings** as you found it in step 1 and delete the `Lantern Orchard check-in` event in Apple Calendar.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/upcoming-meetings-window.md`](../../feature-catalog/meeting-detection/upcoming-meetings-window.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-072
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/upcoming-meetings-window.md`
