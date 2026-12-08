---
title: "MUE-219 -- App updates"
description: "This scenario checks App updates for MUE-219: the update command stays disabled and the About page says where to check."
version: 1.0.0.0
---

# MUE-219 -- App updates

---

## 1. OVERVIEW

This scenario checks that a local build without an update feed offers no working update check. It covers the application menu, the menu bar icon menu and the **Updates** row on **About**.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The installed app is a local development build, which leaves the update feed unset and creates no updater.
- Preproduction and release builds carry a feed, so this scenario does not apply to them.

- Feature ID: MUE-219
- Feature Name: App updates
- Scenario Objective: Confirm that **Check for Updates…** is disabled in both menus and that **About** points to the menu bar.
- Exact Prompt: `I want to check for an app update and see what this build offers.`

### Exact Command Sequence

1. Open the application menu in the menu bar.
2. Look at **Check for Updates…**.
3. Try to choose **Check for Updates…**.
4. Click the app icon in the menu bar to open its menu.
5. Look at **Check for Updates…** in that menu.
6. Try to choose **Check for Updates…** in that menu.
7. Click **About** in the sidebar and read the **App Info** card.

### Expected Signals

- Step 2: **Check for Updates…** is shown in grey and cannot be chosen.
- Step 3: nothing happens and no update window or alert appears.
- Step 5: the same item is grey in the menu bar menu.
- Step 6: nothing happens and no update window appears.
- Step 7: **App Info** shows **Version** with a version value and **Updates** reading **Use the menu bar icon > Check for Updates...**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the item is greyed in both menus and **About** shows the menu bar guidance in the **Updates** row.
- FAIL when **Check for Updates…** can be chosen in either menu or an update window or update banner appears.

### Failure Triage

1. Check the menu bar icon menu as well, because the two menus build the item separately.
2. Open **About** and check whether a banner appears above **App Info**.
3. Quit and reopen Muesli and look at both menus again, because the updater is created only at launch.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the installed build has an update feed.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/updates.md`](../../feature-catalog/app-shell/updates.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-219
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/updates.md`
