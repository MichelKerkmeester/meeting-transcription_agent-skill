---
title: "MUE-009 -- Floating recording indicator"
description: "This scenario checks Floating recording indicator for MUE-009: the floating pill shows the dictation state, stops or cancels a dictation and keeps the place you drop it."
version: 1.0.0.0
---

# MUE-009 -- Floating recording indicator

---

## 1. OVERVIEW

This scenario checks the small floating pill that follows a dictation. The pill shows the dictation state and lets you stop or cancel without returning to the muesli window. It also checks that the place you drag it to is kept for the next dictation.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded and selected. A short test dictation already works.
- Microphone, Accessibility and Input Monitoring are granted.
- In **Appearance**, the **Recording indicator** style is **Classic** and **Keep visible when idle** is on.
- The **Position** row reads **Middle Right**.

- Feature ID: MUE-009
- Feature Name: Floating recording indicator
- Scenario Objective: The floating pill appears at the chosen edge, shows the dictation state, cancels on a click and stays where it is dropped.
- Exact Prompt: `I want to stop or cancel a dictation from the little floating pill and keep it where I put it.`

### Exact Command Sequence

1. Press Command and comma and choose **Appearance**.
2. In **Recording indicator**, set **Position** to **Top Center**.
3. Point at the small pill at the top center of the screen and keep the pointer there.
4. Open TextEdit, click in a new document, hold your dictation key and say `lantern`.
5. With the dictation key still held, click the small cross at the left end of the pill.
6. Release the dictation key.
7. Drag the pill by its middle to the bottom left corner of the screen and release.
8. Hold the dictation key again, say `Kestrelite` and release.

### Expected Signals

- Step 2: the pill moves to the top center of the screen.
- Step 3: the pill widens and shows a short prompt that names your dictation key.
- Step 4: bars in the pill move with your voice and a small cross sits at its left end.
- Step 5: the pill shrinks back to its resting size.
- Step 6: the document gains no text.
- Step 8: the pill shows at the bottom left where you dropped it and `Kestrelite` appears in the document.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the pill shows moving bars during a dictation, a click on the cross leaves the document unchanged, a later dictation pastes its word and the pill stays at the place you dropped it.
- FAIL when the pill shows no moving bars, when the click on the cross adds text, when no word appears after a dictation, or when the pill returns to the top center after the drag.

### Failure Triage

1. Open **Appearance** and check that the **Position** row no longer reads **Top Center** after the drag.
2. Start a hands-free dictation by a double tap on the dictation key and click the middle of the pill. It should stop the dictation and paste the word. While the default Option key is held, any click counts as an Option click and cancels.
3. Quit and reopen muesli, start a dictation and look at the place of the pill.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the recording indicator style is **Notch**, so no floating pill shows.
- Undo: In **Appearance**, set **Position** back to **Middle Right** and leave the style on **Classic**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/floating-indicator.md`](../../feature-catalog/dictation/floating-indicator.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-009
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/floating-indicator.md`
