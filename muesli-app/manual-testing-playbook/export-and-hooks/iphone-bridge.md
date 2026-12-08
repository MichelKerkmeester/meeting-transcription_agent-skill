---
title: "MUE-181 -- Sync with iPhone or iPad"
description: "This scenario checks Sync with iPhone or iPad for MUE-181: the QR window opens with its three lines and copies its setup link without waiting for a device in this build."
version: 1.0.0.0
---

# MUE-181 -- Sync with iPhone or iPad

---

## 1. OVERVIEW

This scenario checks the setup window that links an iPhone or iPad to the private iCloud text sync. It checks the QR code, the three promise lines and the link button on that window. This fork signs the app without the iCloud entitlements, so the window must not start a device wait and must not report a missing device.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is open.
- No iPhone or iPad is linked to this Mac.

- Feature ID: MUE-181
- Feature Name: Sync with iPhone or iPad
- Scenario Objective: The setup window shows the QR code and the three lines, copies the setup link and does not wait for a device.
- Exact Prompt: `I want to open the phone setup window and copy the setup link to see what it offers.`

### Exact Command Sequence

1. Open Muesli and click **Settings** in the sidebar.
2. Choose **General** at the top of Settings.
3. Click **Set up sync** in the **iCloud Sync** section.
4. Read the window that opens.
5. Click **Copy setup link** and watch the button.
6. Close the window with its close button.

### Expected Signals

- Step 3: a window titled **Connect iPhone or iPad** opens and it carries a square QR code.
- Step 4: the window's subtitle reads **Scan once. This window closes when your device connects.**
- Step 4: the window lists **Same iCloud account**, **Text sync only** and **Audio stays local**. The line **Waiting for iPhone or iPad…** never appears.
- Step 5: the button changes to **Copied!** and then back to **Copy setup link**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the window shows the QR code and the three lines, the button copies the setup link and no waiting line appears at any point.
- FAIL when the window waits for a device or reports that no device was found or the button never shows **Copied!**.

### Failure Triage

1. Check that **Settings** opens on **General** with the **iCloud Sync** section in view.
2. Check that the subtitle reads **Scan once. This window closes when your device connects.**, because that line marks the setup window.
3. Check that no phone with muesli open sits near the Mac, because a linked phone closes the window.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the QR window cannot be opened from Settings.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/iphone-bridge.md`](../../feature-catalog/export-and-hooks/iphone-bridge.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-181
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/iphone-bridge.md`
