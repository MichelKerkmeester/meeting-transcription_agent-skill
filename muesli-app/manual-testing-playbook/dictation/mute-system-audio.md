---
title: "MUE-013 -- Mute system audio while dictating"
description: "This scenario checks Mute system audio while dictating for MUE-013: the default output device goes quiet for a dictation and its earlier values come back when the dictation ends."
version: 1.0.0.0
---

# MUE-013 -- Mute system audio while dictating

---

## 1. OVERVIEW

This scenario checks the mute system audio during dictation switch. Muesli quiets the Mac's output for the length of a dictation so the speaker does not bleed into the microphone. When the dictation ends it writes the earlier values back, unless you changed them yourself during the dictation.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded and selected. A short test dictation already works.
- Microphone, Accessibility and Input Monitoring are granted.
- Sound plays on the Mac's own speakers and no headphones or headset are connected.
- **Mute system audio during dictation** is off.

- Feature ID: MUE-013
- Feature Name: Mute system audio while dictating
- Scenario Objective: The Mac's output is silent for the dictation and the earlier level returns after the dictation ends.
- Exact Prompt: `I want the Mac to go quiet while I dictate and come back to its old volume afterwards.`

### Exact Command Sequence

1. Press Command and comma, choose **Dictations** and scroll to the **Advanced** section.
2. Turn on **Mute system audio during dictation**.
3. Play a track and note its level in Control Center.
4. Open TextEdit, click in a new document, hold your dictation key and say `lantern`.
5. Release the dictation key.

### Expected Signals

- Step 2: the switch shows on.
- Step 3: the track is audible at the level you noted.
- Step 4: no sound comes from the Mac's speakers while you speak.
- Step 5: `lantern` appears in the document and after a moment the track is audible again at the level you noted.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the Mac's speakers are silent for the length of the dictation and the earlier level returns after it ends.
- FAIL when the track keeps playing during the dictation, or when the output stays silent or at zero after the dictation ends.

### Failure Triage

1. Check that no headphones are connected, because a headphone output is skipped.
2. Check that sound was playing when the dictation started, because a Mac that plays nothing is skipped.
3. Change the level during the dictation and then release. The level you set should stay, because muesli writes back only a value it muted.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Mac's output is a headphone route, which the switch skips.
- Undo: Turn **Mute system audio during dictation** off and set the volume back to the level you noted.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/mute-system-audio.md`](../../feature-catalog/dictation/mute-system-audio.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-013
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/mute-system-audio.md`
