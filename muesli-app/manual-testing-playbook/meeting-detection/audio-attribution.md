---
title: "MUE-063 -- App audio attribution"
description: "This scenario checks App audio attribution for MUE-063: the meeting app that holds the microphone is the app named on the detected meeting."
version: 1.0.0.0
---

# MUE-063 -- App audio attribution

---

## 1. OVERVIEW

This scenario checks that muesli names the app whose process holds the microphone instead of naming a web page. It needs a desktop meeting app that can hold the microphone on its own, because a browser call is named from its address instead. A Mac without such an app cannot show this behavior by hand.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on and **Auto-record calendar meetings** is switched off.
- Zoom is installed and the macOS microphone request from Zoom is already answered, so Zoom can use the microphone.
- No platform is listed for automatic recording of detected meetings. No screen in the app edits that list, so record `SKIP` when Zoom is listed.
- No calendar event starts within the next five minutes.
- No browser has a meeting page in front. No other meeting app is running.
- No card is on screen when you start.

- Feature ID: MUE-063
- Feature Name: App audio attribution
- Scenario Objective: The detected meeting card carries the name of the desktop app that holds the microphone.
- Exact Prompt: `I want muesli to name the app I am calling from, not just say that a call is going on.`

### Exact Command Sequence

1. Open Zoom.
2. Start a meeting on your own, with the microphone and the speaker on.
3. Speak for 20 seconds.
4. Watch the top right corner of the screen for 30 seconds.

### Expected Signals

- Step 4: a card appears near the top right with **Meeting detected** and **Zoom** under it.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card names the app that holds the microphone.
- FAIL when no card appears while that app holds the microphone or the card names another app.

### Failure Triage

1. Check that the microphone indicator is on in the menu bar while the call runs, so the app really holds the input device.
2. Check that the call is in the Zoom app and not in a browser tab, since a browser page is named from its address.
3. Quit other meeting apps and browsers, then repeat, because a second app that holds the microphone can be named instead.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no desktop meeting app holds the microphone on this Mac.
- Undo: Leave the meeting and quit Zoom.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/audio-attribution.md`](../../feature-catalog/meeting-detection/audio-attribution.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-063
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/audio-attribution.md`
