---
title: "MUE-268 -- Today overview"
description: "This scenario checks Today overview for MUE-268: the Today band shows the fixture recording and the fixture calendar event as cards of today, and its quiet line when the day is empty."
version: 1.0.0.0
---

# MUE-268 -- Today overview

---

## 1. OVERVIEW

This scenario checks the Today band at the top of the Meetings list: a recording made today shows as a recorded card, the fixture calendar event shows as an upcoming card with its join action, and the band leaves the way for a search. The band is the first thing on the page, so a wrong day or a missing event misleads every glance at it.

---

## 2. SCENARIO CONTRACT

Needs: recording, calendar-event

Preconditions:
- Muesli is open and reads the calendar that holds the fixture calendar event.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and was made today.
- The fixture calendar event starts 30 minutes from now. Create it if it is not there yet.
- No meeting is recording.
- At least one folder holds no meeting of today.

- Feature ID: MUE-268
- Feature Name: Today overview
- Scenario Objective: The band lists today's fixture recording and the fixture event in time order with the right count line, and the event card runs its join action from the keyboard.
- Exact Prompt: `I want to see everything on my day at the top of my meeting list.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Read the header of the band under the search field.
3. Read the cards of the band from left to right.
4. Read the thin line under the cards.
5. Press the down arrow until the card of the fixture event is highlighted, then read the bottom bar.
6. Press Command-K, read the panel, then press Escape.
7. Type `lantern` into the field whose placeholder reads **Search meetings…**, then clear it.
8. Open the scope menu right of the search field, pick a folder that holds no meeting of today and read the page, then pick **All meetings**.
9. Delete the fixture calendar event in your calendar, wait one minute and look at the band again.

### Expected Signals

- Step 2: the header reads **Today** with today's weekday, day and month, and a count line that includes `1 recorded` and `1 coming up`.
- Step 3: the recorded card shows the start time, a **Notes ready** or **Processing** tag, the title `Lantern Orchard check-in` and the length. The event card comes after it and shows its time range, a countdown tag such as `in 30 min` and **Join & Transcribe**, or the join default action chosen in Settings.
- Step 4: the line spans the working day with a gray mark for the recording, a mark for the event and a coral tick at the current time.
- Step 5: the highlighted card shows a Return key cap after its action, and the bottom bar shows the same action with a Return key cap.
- Step 6: the panel lists the event's join actions, **Add to meetings**, **Add to folder…** and **Hide from Today**, then closes.
- Step 7: the band steps aside while the search holds text and comes back when it is cleared.
- Step 8: the scope menu shows an up and down chevron after its label. The folder shows no band, since it has no meeting of today; a folder that holds one shows a band with only its own meetings and no calendar event. **All meetings** brings the band back.
- Step 9: the event card is gone and the count line no longer mentions `coming up`. With no other meeting today the band reads **Nothing today yet**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the band shows the recorded card and the event card of today in time order with the right count line, the event card runs from the keyboard, a folder without a meeting of today hides the band and the deleted event leaves the band.
- FAIL when a card of today is missing, a card of another day shows, the count line is wrong or the deleted event stays after a minute.

### Failure Triage

1. Check that the calendar holding the event is turned on under **Settings** > **Meetings**, since the band reads only the calendars muesli follows.
2. Check whether **Only meetings with a link** is on and the event has its video call link, since that switch hides events without one.
3. Check the time zone of the Mac, since the band shows the local day and ends it at local midnight.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no calendar access.
- Undo: Delete the fixture calendar event if step 8 did not.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/today-overview.md`](../../feature-catalog/meetings-library/today-overview.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-268
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/today-overview.md`
