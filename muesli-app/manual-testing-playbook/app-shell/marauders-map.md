---
title: "MUE-227 -- Marauder's Map countdown"
description: "This scenario checks Marauder's Map countdown for MUE-227: a spoken phrase unlocks the countdown, its clip plays on preview and the menu bar counts the seconds before a calendar meeting"
version: 1.0.0.0
---

# MUE-227 -- Marauder's Map countdown

---

## 1. OVERVIEW

This scenario checks that a dictation of the activation phrase unlocks the countdown and that the countdown plays a clip and counts the last seconds in the menu bar before a calendar meeting starts. The feature is hidden until it is unlocked, so a silent unlock is easy to miss without watching for it.

---

## 2. SCENARIO CONTRACT

Needs: recording, calendar-event, permission

Preconditions:
- Muesli is open, microphone and Accessibility access are granted and a dictation model is downloaded.
- Muesli has calendar access and reads the calendar that holds the fixture event, so the next meeting shows in the menu bar title.
- **Show next meeting in menu bar** is on in the Appearance pane of Settings.
- The Appearance pane shows no countdown section yet, so the feature is still locked.

- Feature ID: MUE-227
- Feature Name: Marauder's Map countdown
- Scenario Objective: The spoken phrase reveals the countdown row, the preview plays the clip and the menu bar counts the seconds before the fixture event starts.
- Exact Prompt: `I want to unlock the secret meeting countdown and hear it before my next meeting starts.`

### Exact Command Sequence

1. Create the fixture calendar event with a start two minutes from now.
2. Open Settings, choose **Appearance** and look for a countdown section at the bottom of the pane.
3. Click in a text field of a text editor, start a dictation and say `I solemnly swear that I am up to no good`.
4. Stop the dictation.
5. Watch the floating indicator that appears when the dictation ends.
6. Open Settings, choose **Appearance** and click the preview button whose help text reads **Preview sound**.
7. Watch the menu bar as the start time of the event arrives.

### Expected Signals

- Step 1: the event shows in the calendar with the video call link in its location field.
- Step 2: the Appearance pane shows no countdown section.
- Step 4: the words of the phrase appear in the text editor.
- Step 5: a warning that reads **Mischief Managed** shows on the floating indicator for about three seconds.
- Step 6: the Appearance pane now holds a **Meeting countdown audio** row and a **Mischief Managed** button while the preview plays a short clip.
- Step 7: the menu bar shows the meeting title cut short with `…` and the seconds left, such as `Lantern Orcha… 0:34`. At zero it returns to its usual title.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the countdown row appears after the phrase, the preview plays a clip and the menu bar counts the last seconds of the fixture event
- FAIL when the countdown row never appears, the preview plays no sound or the menu bar shows no countdown while the event starts

### Failure Triage

1. Open the Dictations page and check that the newest row holds `solemnly swear`.
2. Check that the event starts within the next hour and sits in a calendar Muesli reads.
3. Quit and reopen muesli and say the phrase in a fresh dictation.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no dictation reaches the app because microphone access is missing.
- Undo: Open Settings, choose **Appearance**, click **Mischief Managed**, delete the phrase dictation on the **Dictations** page and delete the fixture calendar event.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/marauders-map.md`](../../feature-catalog/app-shell/marauders-map.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-227
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/marauders-map.md`
