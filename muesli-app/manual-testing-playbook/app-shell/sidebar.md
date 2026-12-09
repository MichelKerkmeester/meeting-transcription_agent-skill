---
title: "MUE-207 -- Sidebar navigation"
description: "This scenario checks Sidebar navigation for MUE-207: every sidebar row opens its screen, the Meetings tree folds and the toggle collapses the sidebar to an icon rail."
version: 1.0.0.0
---

# MUE-207 -- Sidebar navigation

---

## 1. OVERVIEW

This scenario checks the sidebar as the navigation of the app. Each row must change the screen, the **Meetings** row must hold the folder list and the toggle must collapse the sidebar to icons and bring it back.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- muesli is open and the dashboard window is in front.
- The sidebar is expanded, not the narrow icon rail.

- Feature ID: MUE-207
- Feature Name: Sidebar navigation
- Scenario Objective: The sidebar rows open their screens, the Meetings tree folds and unfolds and the toggle collapses the sidebar to a rail and restores it.
- Exact Prompt: `I want to move between the muesli screens from the sidebar and fold the sidebar away when I need the space.`

### Exact Command Sequence

1. Note the top of the sidebar, the name **muesli** and the **Search…** button with **⌘F**.
2. Click **Dictations**.
3. Click **Meetings**.
4. Click the chevron button at the right of the **Meetings** row. Its help text reads **Collapse meeting folders**.
5. Click the same button again. Its help text now reads **Expand meeting folders**.
6. Click the sidebar toggle at the top right of the sidebar. Its help text reads **Collapse sidebar**.
7. Click the same toggle again. Its help text now reads **Expand sidebar**.
8. Click **Search…**.

### Expected Signals

- Step 1: the rows below read **Timeline**, **Time Turner**, **Dictations**, **Vidshots**, **Meetings**, **People**, **Chat** and **Dictionary**, with **Models**, **Shortcuts**, **Settings** and **About** at the bottom.
- Step 2: the Dictations screen fills the right side and the row stays highlighted.
- Step 3: the Meetings screen shows and the indented row **All Meetings** carries a count.
- Step 4: the indented rows fold away and the chevron points right.
- Step 5: the rows come back with **All Meetings** again.
- Step 6: the sidebar narrows to a rail of icons where **muesli** and **Search…** are gone.
- Step 7: the full sidebar returns with the same row still highlighted.
- Step 8: a search panel opens over the window with a field that reads **Search all history…**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each row opens its screen, the tree folds and unfolds and the rail keeps the icons and returns the full sidebar.
- FAIL when a row does not change the screen, the tree does not fold or the collapsed sidebar keeps the labels.

### Failure Triage

1. Click the toggle twice more and check the full sidebar returns with the same row selected.
2. Check a folder row was not clicked, because folder rows open a folder instead of folding the tree.
3. Quit muesli and open it again, then check the sidebar starts expanded.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a sidebar left on the narrow icon rail, where the rows are not on screen.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/sidebar.md`](../../feature-catalog/app-shell/sidebar.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-207
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/sidebar.md`
