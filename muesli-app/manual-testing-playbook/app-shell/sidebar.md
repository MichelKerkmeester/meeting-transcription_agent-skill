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

Needs: recording, model-download, permission

Preconditions:
- muesli is open and the dashboard window is in front.
- The sidebar is expanded, not the narrow icon rail.

- Feature ID: MUE-207
- Feature Name: Sidebar navigation
- Scenario Objective: The sidebar rows open their screens, the Meetings tree folds and unfolds and the toggle collapses the sidebar to a rail and restores it.
- Exact Prompt: `I want to move between the muesli screens from the sidebar and fold the sidebar away when I need the space.`

### Exact Command Sequence

1. Note the top of the sidebar, the name **muesli** and the **Search** row with its **⌘F** key cap.
2. Click **Dictations**.
3. Click **Meetings**.
4. Hold the pointer over the **Meetings** row and click the chevron button that shows at its right. Its help text reads **Collapse meeting folders**.
5. Click the same button again. Its help text now reads **Expand meeting folders**.
6. Click the sidebar toggle at the top right of the sidebar. Its help text reads **Collapse sidebar**.
7. Click the same toggle again. Its help text now reads **Expand sidebar**.
8. Click **Search**.
9. Close the search panel with Escape and start a meeting recording from the menu bar icon.
10. Read the **Meetings** row.
11. Click the sidebar toggle to collapse the sidebar and read the **Meetings** icon.
12. Click the **Dictations** icon in the rail, then click the **Meetings** icon.
13. Click **Stop** in the meeting header.
14. Expand the sidebar again and hold the pointer over **Timeline**, then over **Dictations**.
15. Press Command-6.

### Expected Signals

- Step 1: there is no greeting under **muesli**. Small gray headers in sentence case group the 28 point rows: **Library** over **Meetings**, **People** and **Dictionary**, **Capture** over **Timeline**, **Time Turner**, **Dictations** and **Vidshots**, and **App** right after them over **Chat**, **Models**, **Shortcuts**, **Settings** and **About**. **Meetings**, **Dictations** and **Dictionary** show gray counts, and the **New** tags are gray, not blue.
- Step 2: the Dictations screen fills the right side and the row stays highlighted.
- Step 3: the Meetings screen shows the whole library, the **Meetings** row is highlighted with its count, and the folders sit indented under it.
- Step 4: the indented rows fold away and the chevron points right.
- Step 5: the folder rows come back.
- Step 6: the sidebar narrows to a rail of icons where **muesli** and **Search** are gone.
- Step 7: the full sidebar returns with the same row still highlighted.
- Step 8: a search panel opens over the window with a field that reads **Search all history…**.
- Step 9: the meeting page opens with the recording running.
- Step 10: a red dot and a running time sit on the **Meetings** row.
- Step 11: the rail shows the dot at the top right of the **Meetings** icon and no time.
- Step 12: the live meeting page comes back instead of the meeting list.
- Step 13: the dot leaves the row and the rail.
- Step 14: **Timeline** shows **⌘** **3** key caps on its right, and **Dictations** shows **⌘** **1** in place of its count.
- Step 15: the **People** page opens and its row is highlighted.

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
- Undo: open **Meetings**, select the row of the meeting you recorded, press Control-X and confirm **Delete**.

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
