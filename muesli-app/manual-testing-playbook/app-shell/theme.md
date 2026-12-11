---
title: "MUE-217 -- Theme and appearance"
description: "This scenario checks the Dark-only, Raycast-styled theme: no theme or accent choice, neutral gray controls, coral only for live state, Inter text, and a window that stays dark when the Mac is set to Light."
version: 1.1.0.0
---

# MUE-217 -- Theme and appearance

---

## 1. OVERVIEW

This scenario checks the **Appearance** pane and the one Dark theme: near-black backgrounds, neutral gray and white controls with no blue or green, Inter text, and a window that stays dark when macOS is set to Light. It matters because a theme that repaints wrongly can hide a control or make a label unreadable on every screen of the app. The Raycast Style Reference gives the color, text and shape.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open, and setup is finished.
- At least one switch in the **Appearance** section is on, for example **Play sound effects**, so that the on state is visible.

- Feature ID: MUE-217
- Feature Name: Theme and appearance
- Scenario Objective: The **Appearance** pane offers no theme or accent choice, the window stays dark when the Mac is set to Light, and controls are neutral while color marks only meaning.
- Exact Prompt: `I want to check that muesli is always dark and looks like Raycast, with gray controls and no blue.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and then click **Appearance**.
2. Read the **Appearance** section.
3. With the Mac set to Light in System Settings, look at the window and then read the switches on the page.
4. Click **Meetings** in the sidebar and look at the segmented control, the sort menu, the folder chips and any primary button.
5. Open a meeting detail and compare its title, its secondary label and its timestamp.

### Expected Signals

- Step 1: the pane shows the sections **Recording indicator** and **Appearance**, and the **Appearance** section lists **Menu bar icon**, **Show hotkey in menu bar**, **Play sound effects** and **Show next meeting in menu bar**, with no **Theme** row and no **Accent color** row.
- Step 2: the sidebar shows no light, system or dark switcher, and the sidebar text starts at its left margin with no letters cut off.
- Step 3: the window stays dark, with near-black backgrounds and white text, and the switches that are on are light gray.
- Step 4: the selected segment, the sort menu, the folder chips and primary buttons are white or light gray, with no blue or green; a recording meeting shows a coral badge.
- Step 5: the title reads at the primary level, the secondary label dimmer, and the timestamp dimmer again, as three distinct steps, all in Inter.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the pane has no theme or accent choice, the window stays dark when the Mac is set to Light, controls are gray or white, and the three text levels stay distinct.
- FAIL when a theme row, an accent row or a sidebar appearance switcher appears, the window turns light with the Mac, a plain control is blue or green, sidebar text is cut off at the left, or two text levels read the same.

### Failure Triage

1. Look at another page, such as **Dictations**, because the theme paints the whole window and not only this pane.
2. Check the Mac appearance in System Settings, because the window must stay dark there and a light window means the app did not apply its own appearance.
3. Quit and reopen muesli and look again, because the theme is applied at launch.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example setup is not finished on this Mac, so the dashboard and its **Settings** page never open.
- Undo: none; the scenario changes no setting.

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
