---
title: "MUE-214 -- Permissions settings"
description: "This scenario checks Permissions settings for MUE-214: the Permissions section lists each system permission with Granted or a Grant button, opens its own System Settings pane from the arrow beside it and offers a restart."
version: 1.0.0.0
---

# MUE-214 -- Permissions settings

---

## 1. OVERVIEW

This scenario checks the permission rows in **General**: one row per system permission, the state read from macOS, a second button that opens the matching System Settings pane and a last row that offers a restart. These rows are the only place where a missing permission is explained after setup, so a wrong state here sends a user hunting for a fault that is really a switch in System Settings. Verify the state against System Settings itself, not against what the row promises.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open, and setup is finished.
- At least one listed permission is still missing for muesli, so that one row shows a **Grant** button. **Screen Recording** is a usual one.
- Note the state of each row before step 4, so that the run changes nothing.

- Feature ID: MUE-214
- Feature Name: Permissions settings
- Scenario Objective: Each permission row reports its state, the arrow beside a row opens that permission pane in System Settings and the restart row offers a choice.
- Exact Prompt: `I want to check which permissions muesli has and open the right System Settings pane for one that is missing.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **General**.
3. Scroll to the **Permissions** heading.
4. Read the rows for **Microphone**, **Accessibility**, **Input Monitoring**, **Screen Recording** and **Calendars**.
5. Move the pointer over the small arrow button at the end of one of those rows and read its tooltip.
6. Click that arrow button.
7. Quit System Settings, return to muesli and scroll to the last row of the section.
8. Click **Restart muesli…** and then click **Later** in the alert that appears.

### Expected Signals

- Step 2: the **General** pane shows the headings **General** and **Permissions**, with **Local storage** and **Data** below them.
- Step 4: each row shows either **Granted** with a check mark or a **Grant** button, and the **Calendars** row shows **Grant** or **Open Settings**.
- Step 5: the tooltip reads **Open in System Settings**.
- Step 6: System Settings opens in front on the pane for that permission.
- Step 7: the last row says **Already enabled access in System Settings? Restart muesli to apply permission changes.** and shows **Restart muesli…**.
- Step 8: an alert titled **Restart muesli to apply permissions?** appears with the buttons **Restart muesli** and **Later**, and **Later** closes it without a restart.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every listed permission shows **Granted** or a **Grant** button, the arrow opens the pane for its own permission, and the last row offers a restart that **Later** can cancel.
- FAIL when a row shows **Granted** while System Settings lists muesli as off, an arrow opens a different pane, or the restart row is missing.

### Failure Triage

1. Compare one row against System Settings after step 6, because the rows read the system state rather than a stored copy.
2. Come back to the **Permissions** section after System Settings and look again, because the section rereads the state when muesli becomes active.
3. Quit and reopen muesli and look again, because macOS can keep reporting an old grant until the app restarts.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example every permission is already granted, so no row shows a **Grant** button.
- Undo: click **Later** in the restart alert and quit System Settings. No library item and no setting changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/permissions.md`](../../feature-catalog/app-shell/permissions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-214
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/permissions.md`
