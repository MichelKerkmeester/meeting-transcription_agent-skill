---
title: "MUE-206 -- Dashboard window"
description: "This scenario checks Dashboard window for MUE-206: the main window opens in front, closes without quitting the app, reopens on the same screen and stops at a minimum size."
version: 1.0.0.0
---

# MUE-206 -- Dashboard window

---

## 1. OVERVIEW

This scenario checks the main muesli window as a window. It must open in front, close while the app stays in the menu bar, reopen on the same screen and stop at a minimum size. Command-F in the window must open the search panel.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- muesli is open and only its menu bar icon shows.
- The dashboard window is closed.
- The window is not in full screen.

- Feature ID: MUE-206
- Feature Name: Dashboard window
- Scenario Objective: The dashboard window opens in front, closes and reopens on the same screen, resizes down to a stop and opens search on Command-F.
- Exact Prompt: `I want to open the muesli window, close it, open it again and make it smaller.`

### Exact Command Sequence

1. Click the menu bar icon.
2. Choose the item that opens the dashboard. It sits directly above **Start Meeting Recording**.
3. Click **Dictations** in the sidebar.
4. Click the red close button of the window.
5. Click the menu bar icon.
6. Choose the same item as in step 2.
7. Drag the right edge of the window to the left until it stops.
8. Press Command-F.
9. Press Escape.

### Expected Signals

- Step 2: a window opens in front of other apps. Its sidebar sits on the left and the app also shows in the Dock.
- Step 3: the Dictations screen fills the right side and its row stays highlighted.
- Step 4: the window closes, the menu bar icon stays and the app leaves the Dock.
- Step 6: the same window comes back on the Dictations screen at the size it had.
- Step 7: the window stops shrinking while the sidebar and its screen stay fully visible.
- Step 8: a search panel opens over the window with a field that reads **Search all history…**.
- Step 9: the search panel closes and the window takes the keyboard again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the window opens in front, closes without quitting the app, reopens on the same screen, stops at its minimum size and Command-F opens the search panel.
- FAIL when closing the window quits the app, the reopened window loses the selected screen or Command-F does nothing.

### Failure Triage

1. Check the menu bar still holds the muesli icon after the close, then open the window once more.
2. Click the window before pressing Command-F, because the shortcut belongs to that window.
3. Check the window is not in full screen, where the close button is hidden.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a menu bar icon hidden behind other items, so the window cannot be opened from it.
- Undo: drag the right edge back out to the earlier width.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/dashboard-window.md`](../../feature-catalog/app-shell/dashboard-window.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-206
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/dashboard-window.md`
