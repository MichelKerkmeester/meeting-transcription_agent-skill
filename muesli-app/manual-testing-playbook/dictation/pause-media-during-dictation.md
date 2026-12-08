---
title: "MUE-012 -- Pause media during dictation"
description: "This scenario checks Pause media during dictation for MUE-012: media that is playing on the speakers pauses while a dictation records and resumes when it ends."
version: 1.0.0.0
---

# MUE-012 -- Pause media during dictation

---

## 1. OVERVIEW

This scenario checks the pause media during dictation switch. Muesli pauses playback that is already running so the speaker does not play into the microphone, then resumes it after the dictation. The switch only acts on media that is playing and only on a speaker output, so a silent Mac or a headphone session is not a failure of the switch.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded and selected. A short test dictation already works.
- Microphone, Accessibility and Input Monitoring are granted.
- A track or a video with sound is ready to play on the Mac's own speakers.
- No headphones or headset are connected.
- **Pause media during dictation** is off.

- Feature ID: MUE-012
- Feature Name: Pause media during dictation
- Scenario Objective: A playing track stops when the dictation starts and plays again when the dictation ends.
- Exact Prompt: `I want my music to pause while I dictate and come back afterwards.`

### Exact Command Sequence

1. Press Command and comma, choose **Dictations** and scroll to the **Advanced** section.
2. Turn on **Pause media during dictation**.
3. Play a track in Music and confirm that you hear it.
4. Open TextEdit, click in a new document, hold your dictation key and say `lantern`.
5. Release the dictation key.

### Expected Signals

- Step 2: the switch shows on.
- Step 3: the track plays through the Mac's speakers.
- Step 4: the track goes silent while you speak.
- Step 5: the track plays again and `lantern` appears in the document. The track may resume before the word shows.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the track stops while the dictation records and plays again after the dictation ends.
- FAIL when the track keeps playing during the dictation, or when it stays stopped after the dictation ends.

### Failure Triage

1. Repeat with a track that plays in Music, so the app that owns the Now Playing panel is the one you hear.
2. Check that no headphones are connected, because the switch skips a headphone output.
3. Start the dictation while the track is paused. Nothing should start, because muesli pauses only playback it confirmed.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example nothing is playing on the Mac's speakers when the dictation starts.
- Undo: Turn **Pause media during dictation** off. If the track is still paused, press the play key once.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/pause-media-during-dictation.md`](../../feature-catalog/dictation/pause-media-during-dictation.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-012
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/pause-media-during-dictation.md`
