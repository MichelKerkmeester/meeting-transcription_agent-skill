---
title: "MUE-217 -- Theme and appearance"
description: "This scenario checks Theme and appearance for MUE-217: the Appearance pane switches between Light, System, Dark and Ultra Dark, and Ultra Dark turns the backgrounds black while switches keep the saved accent."
version: 1.0.0.0
---

# MUE-217 -- Theme and appearance

---

## 1. OVERVIEW

This scenario checks the **Appearance** pane and what **Ultra Dark** does to the window: black backgrounds, white marks, a stronger border and an accent color kept only for switches. It matters because a theme that repaints wrongly can hide a control or make a label unreadable on every screen of the app. Each theme follows its own style: Light the warm paper of Granola, Dark the near-black of Raycast and Ultra Dark the black of Warp.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open, and setup is finished.
- Note the **Theme** choice and the accent swatch that carries the check mark before step 3, so that Undo can put both back.
- At least one switch in the **Appearance** section is on, for example **Play sound effects**, so that its accent color is visible.

- Feature ID: MUE-217
- Feature Name: Theme and appearance
- Scenario Objective: **Ultra Dark** turns every background black, keeps the saved accent on the switches and marks the accent color row, and **Light** returns a light window without a restart.
- Exact Prompt: `I want to switch muesli to the darkest theme and check that my accent color still shows.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and then click **Appearance**.
2. Read the **Theme** row and note which choice is outlined, then note the accent swatch that carries a check mark.
3. Click **Ultra Dark**.
4. Look at the window and then read the **Accent color** row and the switches on the page.
5. Click a different accent swatch.
6. Click **Light**.

### Expected Signals

- Step 1: the pane shows the sections **Recording indicator** and **Appearance**, and the **Appearance** section lists **Theme**, **Menu bar icon**, **Show hotkey in menu bar**, **Accent color**, **Play sound effects** and **Show next meeting in menu bar**.
- Step 2: the **Theme** row offers **Light**, **System**, **Dark** and **Ultra Dark**, and one of them is outlined.
- Step 3: every background turns black or near black, the text turns a warm white and the lines between the rows turn a faint white.
- Step 4: the **Accent color** row gains the line **Used for toggles in Ultra Dark.** and the switches that are on keep the accent color you had saved.
- Step 5: the switches that are on take the new accent color while the outlined **Ultra Dark** choice stays white.
- Step 6: the window turns light, with a warm off-white sidebar and dark text, and the line under **Accent color** is gone.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when **Ultra Dark** turns the backgrounds black and the accent marks white while the switches that are on keep the saved accent, and **Light** returns a light window without a restart.
- FAIL when a background stays grey in **Ultra Dark**, a switch that is on loses its accent color, a theme choice only shows after a restart, or Light shows a cool grey sidebar instead of the warm off-white.

### Failure Triage

1. Look at another page, such as **Dictations**, because the theme paints the whole window and not only this pane.
2. Check the Mac appearance in System Settings, because **System** follows it and can hide a real change.
3. Quit and reopen muesli and look again, because the saved choice is applied at launch.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example setup is not finished on this Mac, so the dashboard and its **Settings** page never open.
- Undo: choose the **Theme** noted in step 2 and then the accent swatch noted in step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/theme.md`](../../feature-catalog/app-shell/theme.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-217
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/theme.md`
