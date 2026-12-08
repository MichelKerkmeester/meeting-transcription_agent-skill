---
title: "MUE-010 -- Notch recording indicator"
description: "This scenario checks Notch recording indicator for MUE-010: the notch surface reports dictation activity at the top of the screen while the recording indicator style is Notch."
version: 1.0.0.0
---

# MUE-010 -- Notch recording indicator

---

## 1. OVERVIEW

This scenario checks the notch style of the recording indicator during a dictation. The style promises activity around the camera housing and a status that closes again when the dictation ends. A Mac without a camera housing shows the same status at the top center of the screen, so judge the shape you actually see.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded and selected. A short test dictation already works.
- Microphone, Accessibility and Input Monitoring are granted.
- In **Appearance**, the **Recording indicator** style is **Classic**.

- Feature ID: MUE-010
- Feature Name: Notch recording indicator
- Scenario Objective: The Notch card is selected and a dictation shows its state at the top of the screen until the text lands.
- Exact Prompt: `I want to see my dictation at the top of the screen, around the camera notch.`

### Exact Command Sequence

1. Press Command and comma and choose **Appearance**.
2. In **Recording indicator**, click the card titled **Notch**.
3. Open TextEdit, click in a new document, hold your dictation key and say `lantern`.
4. Release the dictation key.
5. Hold the dictation key again and say `Kestrelite`.
6. With the dictation key still held, click the small cross at the right end of the status at the top of the screen.

### Expected Signals

- Step 2: the **Notch** card takes the filled circle and the note **Shows during recording and processing. Click the logo or status to open muesli. On external displays, it appears at the top center.** replaces **Keep visible when idle**, **Position** and **Show keyboard shortcut on hover**.
- Step 3: at the top of the screen, beside the camera housing, **Listening** shows with a moving waveform.
- Step 4: **Transcribing** shows, then `lantern` appears in the document and the status closes.
- Step 6: the status closes and the document gains no text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the note replaces the three rows and a dictation shows **Listening** and then **Transcribing** at the top of the screen.
- FAIL when the three rows stay after **Notch** is chosen, when no status shows at the top during a dictation, or when the dictated text never lands in the document.

### Failure Triage

1. Look at the built-in display. A Mac without a camera housing shows the same status at the top center of the screen.
2. Click **Classic** and dictate once, to check that dictation itself works.
3. Quit and reopen muesli and read which style card holds the filled circle.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the dictation does not start because its model, the microphone or Input Monitoring access is missing.
- Undo: In **Appearance**, click the **Classic** card.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/notch-indicator.md`](../../feature-catalog/dictation/notch-indicator.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-010
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/notch-indicator.md`
