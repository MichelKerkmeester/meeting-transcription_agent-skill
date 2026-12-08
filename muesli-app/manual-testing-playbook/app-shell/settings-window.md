---
title: "MUE-209 -- Settings window and panes"
description: "This scenario checks Settings window and panes for MUE-209: the Settings item fills the dashboard window with a picker of five panes that each draw their own rows."
version: 1.0.0.0
---

# MUE-209 -- Settings window and panes

---

## 1. OVERVIEW

This scenario checks the Settings screen as one page inside the dashboard window. The pane picker must switch the pane in place. The pane chosen last must still be there when the screen comes back.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- muesli is open and onboarding is finished.
- The dashboard window is closed.

- Feature ID: MUE-209
- Feature Name: Settings window and panes
- Scenario Objective: The Settings item opens the Settings screen in the dashboard window, the picker switches panes in place and the pane chosen last comes back.
- Exact Prompt: `I want to open the muesli settings and move between the panes without opening new windows.`

### Exact Command Sequence

1. Click the menu bar icon.
2. Choose **Settings…**.
3. Note the page title **Settings** and the picker with **General**, **Dictations**, **Meetings**, **Appearance** and **Experimental**.
4. Click **Appearance**.
5. Click **Experimental**.
6. Click **Dictations** in the sidebar.
7. Click **Settings** in the sidebar.
8. Click **General**.

### Expected Signals

- Step 2: one window opens, the dashboard, with the sidebar on the left and the Settings screen on the right. No small settings window appears.
- Step 3: the title reads **Settings** and the picker offers the five pane names.
- Step 4: the pane shows a **Recording indicator** section and an **Appearance** section with the **Menu bar icon** row.
- Step 5: the pane shows the **Vidshot** and **Computer Use** sections.
- Step 6: the Dictations screen replaces the Settings screen.
- Step 7: the Settings screen returns with **Experimental** still chosen.
- Step 8: the pane shows the **General** section with the **Launch at login** and **Open dashboard on launch** rows.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each pane name swaps the rows in place and the Settings screen comes back on the pane chosen last.
- FAIL when a pane name does nothing, a second window opens or the Settings screen comes back on another pane.

### Failure Triage

1. Click **General**, then **Appearance** again and check that both panes draw their rows.
2. Widen the window and check the picker still offers the same five names.
3. Close and reopen the dashboard window, then check the Settings screen again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example onboarding that is not finished, so the dashboard never opens.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/settings-window.md`](../../feature-catalog/app-shell/settings-window.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-209
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/settings-window.md`
