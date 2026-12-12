---
title: "MUE-088 -- Recording player"
description: "This scenario checks Recording player for MUE-088: the saved audio of a completed meeting plays in the media bar and a drag on its waveform moves the position."
version: 1.0.0.0
---

# MUE-088 -- Recording player

---

## 1. OVERVIEW

This scenario checks the audio player that sits above the notes of a completed meeting. It plays the fixture recording, pauses it and seeks by dragging on the waveform. It matters because the saved audio is the only way back to a passage that the transcript got wrong.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- **Save meeting recording** in **Settings** under **Meetings** is set to **Always**. The default is **Never**, which keeps no audio. Note your value first.
- A fixture recording of the fixture script exists in **Meetings**, it is completed, it kept its audio and it was captured without a screen recording. Record the fixture script through the app after the setting above if the library has none.

- Feature ID: MUE-088
- Feature Name: Recording player
- Scenario Objective: The saved audio plays from the media bar, pauses and seeks to another time by a drag on the waveform.
- Exact Prompt: `I want to play back the recording of my meeting and jump to a later part.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the fixture recording.
2. Click the key-cap play button at the left of the bar above the notes.
3. Click the same button again.
4. Drag across the waveform to the right.
5. Click the key-cap play button once more.
6. Click the button whose help text reads **Back 15 seconds** twice.
7. Read the speed menu at the right of the bar.
8. Choose **1.5x** from that menu.
9. Press Space.
10. Click in the notes area and press Space.

### Expected Signals

- Step 1: a bar above the notes shows a key-cap play button, a waveform and a readout that starts at `0:00`.
- Step 2: the button shows a pause icon, the waveform fills from the left and the readout counts up.
- Step 3: the readout stops changing and the button shows a play icon again.
- Step 4: the readout jumps to a later time and the filled part of the waveform ends where you dragged.
- Step 5: the audio plays on from that later time.
- Step 6: the readout falls by about half a minute and the filled part of the waveform moves back with it.
- Step 7: the menu reads `1x`, and its list holds `1x`, `1.25x`, `1.5x` and `2x` with a checkmark beside `1x`.
- Step 8: the menu reads `1.5x` and the audio runs faster.
- Step 9: the audio swaps between playing and paused with no click on a button.
- Step 10: a space appears in the notes and the audio keeps the state it had.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the audio plays, the readout follows it and a drag on the waveform moves the readout to another time.
- FAIL when no player shows in the meeting, or the readout stays at `0:00` after play, or a drag on the waveform leaves the readout where it was.

### Failure Triage

1. Check whether the bar reads **Recording unavailable**, which means the saved audio is gone.
2. Open another completed fixture recording and try its player.
3. Check the Mac output volume and the output device.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture recording exists to play.
- Undo: click the key-cap play button to pause the audio and set **Save meeting recording** back to your value. Playback changes no meeting.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/recording-player.md`](../../feature-catalog/meetings-library/recording-player.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-088
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/recording-player.md`
