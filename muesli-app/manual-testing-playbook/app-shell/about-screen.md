---
title: "MUE-225 -- About screen"
description: "This scenario checks About screen for MUE-225: the About page shows the version and the update guidance, opens the report sheet and reveals the app data folder in Finder"
version: 1.0.0.0
---

# MUE-225 -- About screen

---

## 1. OVERVIEW

This scenario checks that the About page shows the app version, the update guidance, the report sheet and the folder that holds the app data. A user reads this page before reporting a problem, so a wrong version or a dead button sends a report off course.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and its dashboard window is open.
- No report sheet is open.

- Feature ID: MUE-225
- Feature Name: About screen
- Scenario Objective: The About page shows the version and the update guidance, opens the report sheet and reveals the app data folder in Finder.
- Exact Prompt: `I want to read the app version and open the folder that holds my app data.`

### Exact Command Sequence

1. Click **About** in the sidebar.
2. Read the value beside **Version** and the text beside **Updates**.
3. Click **Open Report**.
4. Click **Not Now** in the sheet.
5. Scroll down past the Privacy card and check the credited entries at the bottom of the page.
6. Scroll back to the folder path and click **Open**.
7. Switch to the Finder window that opens.

### Expected Signals

- Step 1: a page headed **About** opens with the **Version** and **Updates** rows in the first card.
- Step 2: the version reads as `v` followed by the version number of the installed app, while the guidance reads **Use the menu bar icon > Check for Updates...**.
- Step 3: a sheet opens with the title **Report a Problem**, a monospaced report body and the buttons **Not Now** and **Open GitHub Issue**.
- Step 4: the sheet closes and the About page shows again.
- Step 5: the Privacy card holds the row **Disable anonymous analytics** with a switch. Further down the credits list names such as **FluidAudio by FluidInference** with one line about each.
- Step 6: a Finder window opens at the folder path printed above the button.
- Step 7: the Finder window shows the same folder as that path.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the version and the guidance show, the report sheet opens and closes with **Not Now** and the Open button reveals the folder printed on the page
- FAIL when the version row is missing, the report button opens nothing or the Open button reveals a different folder

### Failure Triage

1. Check that no report sheet is open behind the dashboard window.
2. Quit and reopen muesli, then open the About page again.
3. Copy the folder path from the page and open it from Finder with Go to Folder.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the dashboard window is closed and the About row cannot be reached.
- Undo: Nothing to undo. Close the Finder window that the Open button revealed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/about-screen.md`](../../feature-catalog/app-shell/about-screen.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-225
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/about-screen.md`
