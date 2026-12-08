---
title: "MUE-065 -- Detected meeting notifications"
description: "This scenario checks Detected meeting notifications for MUE-065: the switch turns the detected meeting card off and hides the muted app list."
version: 1.0.0.0
---

# MUE-065 -- Detected meeting notifications

---

## 1. OVERVIEW

This scenario checks the **Auto-detected meetings** switch in **Settings**. With the switch off no card appears for a call in a browser and the muted app list under the switch is hidden. With the switch on again the card comes back.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on and **Auto-record calendar meetings** is switched off.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Accessibility**, so muesli can read the page address of another app.
- No platform is listed for automatic recording of detected meetings. No screen in the app edits that list, so record `SKIP` when a platform is listed.
- No card is on screen when you start.
- No calendar event starts within the next five minutes.

- Feature ID: MUE-065
- Feature Name: Detected meeting notifications
- Scenario Objective: The switch hides the muted app list and stops the card while it is off and restores both when it is switched on again.
- Exact Prompt: `I want to turn the detected meeting card off for a while and back on when I need it.`

### Exact Command Sequence

1. Click the muesli icon in the menu bar and choose **Settings…**.
2. Click **Meetings** in the row of sections under the **Settings** title.
3. Click the **Auto-detected meetings** switch off.
4. In Safari, open `https://meet.google.com/abc-defg-hij`.
5. Watch the top right corner of the screen for 30 seconds.
6. Click the muesli icon in the menu bar and choose **Settings…**.
7. Click the **Auto-detected meetings** switch on.
8. Click the Safari window.
9. Watch the top right corner of the screen for 30 seconds.

### Expected Signals

- Step 2: **Meeting Notifications** holds the **Auto-detected meetings** row with the text "Detects calls from browser, camera, microphone, or app audio activity." and the line "Don't notify me when a call is detected in these apps:" below it, over a grid of app buttons.
- Step 3: that line and the app buttons disappear.
- Step 5: no card appears in the top right corner while the switch is off.
- Step 7: the line and the app buttons come back.
- Step 9: a card appears near the top right with **Meeting detected** and **Google Meet** under it.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the muted app list hides with the switch off and no card appears and the card returns with the switch on.
- FAIL when a card appears while the switch is off or the muted app list stays visible while the switch is off or no card appears after the switch is turned back on.

### Failure Triage

1. Check that the switch really reads off and that Safari is the frontmost app on the fixture link.
2. Check the **Accessibility** row, then quit and reopen muesli and repeat steps 2 to 9.
3. A platform listed for automatic recording starts a recording by itself. The app has no screen for that list, so record `SKIP` when a recording starts without a card.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Accessibility permission is granted to muesli.
- Undo: Turn the **Auto-detected meetings** switch back on if you left it off. Close the tab in Safari.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/detection-notification-setting.md`](../../feature-catalog/meeting-detection/detection-notification-setting.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-065
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/detection-notification-setting.md`
