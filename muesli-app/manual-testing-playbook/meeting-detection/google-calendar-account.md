---
title: "MUE-077 -- Google Calendar account"
description: "This scenario checks Google Calendar account for MUE-077: muesli lists the calendars macOS provides and sends a person to Internet Accounts, with no Google sign-in of its own."
version: 1.0.0.0
---

# MUE-077 -- Google Calendar account

---

## 1. OVERVIEW

This scenario checks how muesli gets a Google calendar. The sign-in layer behind it has no control on any screen, so a person adds the account in macOS Internet Accounts and muesli reads the calendars macOS then provides. This scenario checks that visible path and records the missing sign-in as its blocker.

---

## 2. SCENARIO CONTRACT

Needs: calendar-event, permission

Preconditions:
- Muesli is installed and open.
- Calendar access is granted and at least one calendar exists in Calendar on this Mac.
- The fixture calendar event exists with a start five minutes from now and the link in its location field.
- **Only show events with a meeting link** is on.

- Feature ID: MUE-077
- Feature Name: Google Calendar account
- Scenario Objective: The **Calendars** section lists the calendars of this Mac by account with two links into macOS, and no Google sign-in control exists anywhere in the app.
- Exact Prompt: `I want to see my Google calendar meetings in muesli and I am looking for where to connect that account.`

### Exact Command Sequence

1. Open **Settings…** from the muesli menu and click **Meetings** in the settings section picker.
2. Scroll to **Calendars** and read the **Calendar access** row.
3. Read the account groups below it and the line **Choose calendars to show meetings from.**
4. Click **Manage accounts…**.
5. Close System Settings.
6. Click **Open Calendar…**.
7. Look through the **Calendars** section and the **Meetings** page for a Google sign-in row.

### Expected Signals

- Step 2: **Calendar access** shows **Granted** with a checkmark.
- Step 3: one or more account groups appear, each naming its account and the number of calendars it holds, and each calendar shows a tick while it is included.
- Step 4: System Settings opens.
- Step 6: Calendar opens.
- Step 7: no row offers a Google sign-in, a Google connection or a disconnect, and the **Today** band on the **Meetings** page still shows the card for `Lantern Orchard check-in`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the calendars of this Mac are listed by account, both links open their macOS app and no Google sign-in control appears anywhere in muesli.
- FAIL when the **Calendars** section lists no calendar while Calendar shows one or a link opens nothing, or a Google sign-in control appears and connects nothing.

### Failure Triage

1. Check that **Calendar access** reads **Granted**. Without it the row shows an action button in place of the calendar list.
2. Check that the calendars are enabled in Calendar itself. A disabled calendar never reaches muesli.
3. Quit and reopen muesli, then open **Calendars** again. The list is read each time the pane appears, so one slow read can leave **Loading calendars…** behind.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example muesli has no Calendar access.
- Undo: nothing in muesli changed. Delete the fixture calendar event and close System Settings and Calendar if you left them open.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/google-calendar-account.md`](../../feature-catalog/meeting-detection/google-calendar-account.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-077
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/google-calendar-account.md`
