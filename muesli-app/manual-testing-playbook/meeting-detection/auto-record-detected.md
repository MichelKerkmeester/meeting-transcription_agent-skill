---
title: "MUE-067 -- Auto-record detected meetings"
description: "This scenario checks Auto-record detected meetings for MUE-067: a detected meeting on a listed platform starts recording by itself with no prompt"
version: 1.0.0.0
---

# MUE-067 -- Auto-record detected meetings

---

## 1. OVERVIEW

This scenario checks that a detected browser meeting starts recording by itself, with no **Meeting detected** prompt, when its platform stands in the auto-record list. The point of the list is a call that begins before the person reaches the mouse. That list has no screen in Settings, so it is put in place before the run and everything after that is done in the app.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- The setting `auto_record_detected_meeting_platforms` holds `googleMeet` and was in place before muesli launched. No screen in the app can set it.
- muesli holds the Accessibility permission, shown as **Granted** next to **Accessibility** in the **General** pane of Settings.
- **Auto-detected meetings** is turned on in the **Meeting Notifications** section of the **Meetings** pane in Settings.
- Chrome is open and no tab is on a meeting link.
- No meeting is recording.
- No calendar event in muesli carries the fixture meeting link, so the new recording takes the platform name.

- Feature ID: MUE-067
- Feature Name: Auto-record detected meetings
- Scenario Objective: A detected Google Meet call starts a recording with no prompt and the new meeting shows in the library as recording.
- Exact Prompt: `I want a call on a platform I trust to start recording by itself without asking me first.`

### Exact Command Sequence

1. In **Settings**, click **Meetings** and check that the switch for **Auto-detected meetings** is on.
2. Open a Chrome tab at `https://meet.google.com/abc-defg-hij` and keep that tab in the front window.
3. Click the Muesli window, then click the Chrome window again and stay in Chrome for a minute.
4. Switch to Muesli and click **Meetings** in the sidebar.
5. Run `muesli-cli meetings list --limit 3`.
6. Click **Stop** in the banner above the meeting list.

### Expected Signals

- Step 3: no **Meeting detected** prompt appears during that minute.
- Step 4: a banner above the meeting list shows the title **Google Meet** and the text **Recording now**.
- Step 5: the command exits with status 0 and its newest entry carries the title `Google Meet`.
- Step 6: the banner leaves the page and the meeting stays in the list with its notes.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no prompt appears, the banner above the meeting list reads **Recording now** and the command lists a meeting titled `Google Meet`.
- FAIL when a **Meeting detected** prompt appears for the listed platform or no recording starts within a minute of the meeting tab sitting in front.

### Failure Triage

1. Check that **Accessibility** shows **Granted** in the **General** pane of Settings and grant it if it does not.
2. Check that no window sits above the Chrome tab, so the tab really is the front window of the front app.
3. Quit muesli, confirm that `auto_record_detected_meeting_platforms` still holds `googleMeet`, reopen muesli and try the run once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the auto-record list does not hold `googleMeet` and no screen in the app can set it.
- Undo: click **Stop** if a recording still runs, hover the new meeting row in **Meetings**, click the delete button whose help text reads **Delete meeting** and confirm with **Delete**, then close the Chrome tab.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/auto-record-detected.md`](../../feature-catalog/meeting-detection/auto-record-detected.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-067
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/auto-record-detected.md`
