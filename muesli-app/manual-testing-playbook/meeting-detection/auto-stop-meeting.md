---
title: "MUE-068 -- Stop recording when a meeting ends"
description: "This scenario checks Stop recording when a meeting ends for MUE-068: the switch turns on and a lost call signal raises the stop prompt"
version: 1.0.0.0
---

# MUE-068 -- Stop recording when a meeting ends

---

## 1. OVERVIEW

This scenario checks the **Stop recording when a meeting ends** switch and the **Meeting signal lost** prompt that follows once the meeting app stops reporting a call. The prompt is the last guard before a recording runs on into the rest of the day. A silent automatic stop needs the call app to hold its own system sleep assertion, which a written run cannot force, so this run checks the prompt and the stop it offers.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- muesli holds the Accessibility permission, shown as **Granted** next to **Accessibility** in the **General** pane of Settings.
- **Auto-detected meetings** is turned on in the **Meeting Notifications** section of the **Meetings** pane in Settings.
- Chrome is open and no tab is on a meeting link.
- No meeting is recording.
- No calendar event in muesli carries the fixture meeting link.

- Feature ID: MUE-068
- Feature Name: Stop recording when a meeting ends
- Scenario Objective: With the switch on, losing the meeting tab raises the **Meeting signal lost** prompt and **Stop Transcribing** ends the recording.
- Exact Prompt: `I want muesli to notice when my call ends and offer to stop the recording.`

### Exact Command Sequence

1. In **Settings**, click **Meetings**, scroll to the **Recording** section and note whether **Stop recording when a meeting ends** is on.
2. Turn the **Stop recording when a meeting ends** switch on and read the description under the row.
3. Open a Chrome tab at `https://meet.google.com/abc-defg-hij` and keep that tab in the front window.
4. Click the Muesli window, then click the Chrome window again and wait for a **Meeting detected** prompt.
5. Click **Start Transcribing** in that prompt.
6. Run `muesli-cli meetings list --limit 3`.
7. Close the Chrome tab and wait thirty seconds.
8. Click **Stop Transcribing** in the **Meeting signal lost** prompt.

### Expected Signals

- Step 2: the switch shows on and the row names Zoom, Teams, Webex and browser meetings.
- Step 5: the **Meeting detected** prompt closes.
- Step 6: the command exits with status 0 and its newest entry carries the status `recording`.
- Step 7: a **Meeting signal lost** prompt appears near the top right of the screen with the text **Recording continues. Stop if the meeting ended.** and a **Stop Transcribing** button.
- Step 8: the recording stops and the meeting leaves the banner.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch stays on, the command lists the meeting as `recording`, the **Meeting signal lost** prompt appears within a minute of closing the tab and **Stop Transcribing** ends the recording.
- FAIL when the switch turns itself off or no recording starts or no stop prompt appears after the meeting tab closes or **Stop Transcribing** leaves the recording running.

### Failure Triage

1. Check on the **Meetings** page that the banner still reads **Recording now** before step 7, so a recording exists to stop.
2. Point at the prompt to hold its countdown while you read it.
3. Check that no other browser holds a tab at the same meeting link, which would keep the call signal alive.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no detected recording ever starts so there is no call signal to lose.
- Undo: set **Stop recording when a meeting ends** back to the value you noted in step 1, then hover the fixture meeting row in **Meetings**, click the delete button whose help text reads **Delete meeting** and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/auto-stop-meeting.md`](../../feature-catalog/meeting-detection/auto-stop-meeting.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-068
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/auto-stop-meeting.md`
