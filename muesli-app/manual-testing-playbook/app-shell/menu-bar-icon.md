---
title: "MUE-205 -- Menu bar icon"
description: "This scenario checks Menu bar icon for MUE-205: the tile chosen in the Appearance pane replaces the mark in the menu bar and in the sidebar header."
version: 1.0.0.0
---

# MUE-205 -- Menu bar icon

---

## 1. OVERVIEW

This scenario checks the **Menu bar icon** row in the **Appearance** pane. Choosing another symbol must change the mark in the menu bar straight away. Choosing the earlier tile must bring the old mark back.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- muesli is open and its icon shows in the menu bar.
- The dashboard window is open and its sidebar is expanded, not the narrow icon rail.

- Feature ID: MUE-205
- Feature Name: Menu bar icon
- Scenario Objective: The tile chosen under **Menu bar icon** becomes the menu bar mark and the earlier tile restores the old mark.
- Exact Prompt: `I want to change the little symbol muesli shows in the menu bar and then put it back.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Appearance** in the settings pane picker.
3. Find the **Menu bar icon** row and note which tile carries the selection outline. Hover over a tile to read its name.
4. Click the tile whose help text reads **Microphone**.
5. Look at the menu bar beside the clock.
6. Look at the top of the sidebar.
7. Click the tile whose help text reads **muesli Logo**.
8. Look at the menu bar again.

### Expected Signals

- Step 2: the pane shows a **Recording indicator** section and an **Appearance** section.
- Step 3: the row holds a line of small icon tiles and the current choice carries an outline.
- Step 4: the outline moves to the **Microphone** tile.
- Step 5: the menu bar shows a microphone symbol where the muesli mark was.
- Step 6: the mark at the top of the sidebar is a microphone too.
- Step 7: the outline moves to the **muesli Logo** tile.
- Step 8: the menu bar shows the muesli waveform mark again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the menu bar symbol changes to the microphone and back while the outline follows the tile that was clicked.
- FAIL when the menu bar keeps the old symbol after a tile is clicked or the earlier mark does not come back.

### Failure Triage

1. Click the two tiles once more and check the outline and the menu bar mark change together.
2. Check the icon is not hidden, because a full menu bar can push it out of view.
3. Quit muesli and open it again, then check the chosen mark is still shown.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a menu bar too full to show the muesli icon.
- Undo: click the tile noted in step 3, so the earlier mark is back.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/menu-bar-icon.md`](../../feature-catalog/app-shell/menu-bar-icon.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-205
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/menu-bar-icon.md`
