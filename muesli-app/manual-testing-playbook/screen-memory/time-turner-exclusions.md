---
title: "MUE-160 -- Excluded apps"
description: "This scenario checks Excluded apps for MUE-160: the app in front joins the exclusion list from the menu bar and stops adding screen history until it is removed."
version: 1.0.0.0
---

# MUE-160 -- Excluded apps

---

## 1. OVERVIEW

This scenario checks that the Time Turner menu can exclude the app in front, that the settings list it and that a later history read holds no new capture of it. Exclusions are how a private app stays out of the saved screen history.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Time Turner is on, with Screen Recording and Accessibility granted to Muesli.
- Screen history is running, not paused.
- TextEdit is not in the **Excluded apps** list.
- The Muesli item is visible in the menu bar.

- Feature ID: MUE-160
- Feature Name: Excluded apps
- Scenario Objective: The frontmost app joins the exclusion list from the menu bar, shows under **Excluded apps** and stops adding captures while it is listed.
- Exact Prompt: `I want to keep one app out of my screen history and see that it is on the skip list.`

### Exact Command Sequence

1. Open TextEdit, write `Velmoor lanterns` in a new document and leave that window in front for about twenty seconds.
2. Run `muesli-cli time-turner history --last 10m --app TextEdit` in Terminal.
3. Click the TextEdit window once to bring it to the front, then open the Muesli menu in the menu bar and hover **Time Turner**.
4. Click the item **Exclude “TextEdit”**.
5. Wait about two minutes.
6. Switch to TextEdit and type for about twenty seconds.
7. Run `muesli-cli time-turner history --last 1m --app TextEdit` in Terminal.
8. Click **Time Turner** in the sidebar.
9. Click the gear button whose help text reads **Time Turner settings**.

### Expected Signals

- Step 2: the command exits with status 0 and `data.observations` holds at least one TextEdit capture.
- Step 4: the menu closes, and opening the **Time Turner** submenu again offers no exclude item for TextEdit.
- Step 7: the command exits with status 0 and `data.observations` is an empty list.
- Step 9: the settings sheet lists TextEdit under **Excluded apps** with a **Remove** button on its row.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the menu item adds TextEdit to **Excluded apps** and the read after that holds no new TextEdit capture.
- FAIL when the **Time Turner** submenu offers no exclude item while TextEdit is in front. Also FAIL when TextEdit is missing from **Excluded apps** or new TextEdit captures appear after the exclusion.

### Failure Triage

1. Bring TextEdit to the front before opening the menu, because the item names the app that is in front at that moment.
2. Run `muesli-cli info` and check that the support path is the one the app you are testing writes to.
3. Check the clock, because the read in step 7 only covers the last minute of capture.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Screen Recording is not granted, so no screen history is written at all.
- Undo: click **Remove** on the TextEdit row under **Excluded apps**, then close the TextEdit document without saving. No other setting is changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner-exclusions.md`](../../feature-catalog/screen-memory/time-turner-exclusions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-160
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner-exclusions.md`
