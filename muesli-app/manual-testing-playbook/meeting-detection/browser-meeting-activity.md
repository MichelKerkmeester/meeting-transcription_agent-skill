---
title: "MUE-060 -- Browser call detection"
description: "This scenario checks Browser call detection for MUE-060: a meeting page in the front browser window is detected by its address alone."
version: 1.0.0.0
---

# MUE-060 -- Browser call detection

---

## 1. OVERVIEW

This scenario checks that muesli reads the address of the frontmost browser window and reports a call from that address alone. No microphone and no camera are in use, so the address is the only signal. The same browser on an ordinary page must produce no card.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Accessibility**, so muesli can read the page address of another app.
- No meeting app is running. The microphone and the camera are idle.
- No platform is listed for automatic recording of detected meetings. No screen in the app edits that list, so record `SKIP` when a platform is listed.
- No calendar event starts within the next five minutes.

- Feature ID: MUE-060
- Feature Name: Browser call detection
- Scenario Objective: A meeting page in the front browser window is reported as a detected meeting, while an empty page in the same window is not.
- Exact Prompt: `I keep my calls in a browser tab and I want muesli to notice the call by itself.`

### Exact Command Sequence

1. Open Safari on a new empty tab.
2. Watch the top right corner of the screen for 30 seconds.
3. Type `https://meet.google.com/abc-defg-hij` into the address bar and press Return.
4. Watch the top right corner of the screen for 30 seconds.

### Expected Signals

- Step 1: the address bar stands empty, so Safari shows no meeting address.
- Step 2: no card appears, because an empty page is not a meeting.
- Step 4: a card appears near the top right with **Meeting detected** and **Google Meet** under it, plus a **Start Transcribing** button.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the empty page produces no card and the fixture meeting page produces the **Meeting detected** card naming **Google Meet**.
- FAIL when no card appears for the meeting page or a card appears for the empty page.

### Failure Triage

1. Click inside the page and check that Safari is the frontmost app, since only the front browser window is read.
2. Check that the address bar still shows the fixture link and that the page did not move to a sign-in address instead.
3. Check that the **Accessibility** row shows **Granted** and allow the macOS request if one appears while muesli reads a browser window.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Accessibility permission is granted to muesli.
- Undo: Close the tab in Safari. Nothing else changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/browser-meeting-activity.md`](../../feature-catalog/meeting-detection/browser-meeting-activity.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-060
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/browser-meeting-activity.md`
