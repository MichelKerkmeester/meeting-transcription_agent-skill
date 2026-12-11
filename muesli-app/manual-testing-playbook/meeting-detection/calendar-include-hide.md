---
title: "MUE-071 -- Include or hide calendars"
description: "This scenario checks Include or hide calendars for MUE-071: hiding the calendar that holds the fixture event removes it from the meeting list"
version: 1.0.0.0
---

# MUE-071 -- Include or hide calendars

---

## 1. OVERVIEW

This scenario checks that the buttons in the **Calendars** section decide which calendars feed the meeting list. Hiding a calendar is how a person keeps a private calendar out of the meetings without taking Calendar access away. The fixture event sits alone in its own calendar so the change is easy to follow.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open.
- muesli holds Calendar access, shown as **Granted** in the **Calendar access** row of the **Calendars** section in the **Meetings** pane.
- The fixture calendar event exists in a calendar named `Lantern Orchard` that holds no other event, and it falls on today, since the **Today** band shows only today's events and hides while a folder is shown.
- Every calendar is included before step 1.

- Feature ID: MUE-071
- Feature Name: Include or hide calendars
- Scenario Objective: Hiding the `Lantern Orchard` calendar drops the fixture event from the meeting list and including the calendar again brings the event back.
- Exact Prompt: `I want to keep one of my calendars out of the meeting list and put it back later.`

### Exact Command Sequence

1. In Muesli, click **Meetings** in the sidebar and find the card for `Lantern Orchard check-in` in the **Today** band.
2. In **Settings**, click **Meetings** and scroll to the **Calendars** section.
3. Click the button for the `Lantern Orchard` calendar so its box empties.
4. Click **Meetings** in the sidebar.
5. In **Settings**, click **Meetings**, then click the `Lantern Orchard` button again so its box fills.
6. Click **Meetings** in the sidebar.

### Expected Signals

- Step 1: the **Today** band shows a card for `Lantern Orchard check-in` with its time range.
- Step 3: the `Lantern Orchard` button shows an empty box and its name turns grey.
- Step 4: the **Today** band shows no card for `Lantern Orchard check-in`.
- Step 5: the box fills again and the name returns to its normal color.
- Step 6: the card for `Lantern Orchard check-in` is back in the **Today** band.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the fixture event leaves the meeting list once its calendar is hidden and returns once the calendar is included again.
- FAIL when the fixture event stays in the list while its calendar is hidden or does not return after the calendar is included again.

### Failure Triage

1. Check that the button you clicked belongs to the `Lantern Orchard` calendar and not to another calendar with a similar name.
2. Open the **Meetings** page again, since the list is rebuilt when the page is drawn.
3. Check that the **Calendar access** row still reads **Granted**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture event is not in the meeting list before step 1.
- Undo: confirm every calendar button shows a filled box, then delete the `Lantern Orchard check-in` event in Apple Calendar and the `Lantern Orchard` calendar if you made it for this run.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/calendar-include-hide.md`](../../feature-catalog/meeting-detection/calendar-include-hide.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-071
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/calendar-include-hide.md`
