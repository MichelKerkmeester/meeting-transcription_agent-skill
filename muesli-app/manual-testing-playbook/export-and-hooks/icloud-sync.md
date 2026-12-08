---
title: "MUE-180 -- iCloud sync"
description: "This scenario checks iCloud sync for MUE-180: the setup action opens its window and leaves sync off, with no sync time and no error."
version: 1.0.0.0
---

# MUE-180 -- iCloud sync

---

## 1. OVERVIEW

This scenario checks the iCloud Sync section in Settings and the sync button on a page header. This fork signs the app without the iCloud entitlements, so sync cannot start on this Mac and the app keeps offering the setup action. The check is that the section stays in that state and never claims a sync or an error.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is open.
- No iPhone or iPad is linked to this Mac.

- Feature ID: MUE-180
- Feature Name: iCloud sync
- Scenario Objective: The app keeps iCloud sync off without an error and offers the setup action only.
- Exact Prompt: `I want to see what muesli says about iCloud sync and whether it can turn it on in this build.`

### Exact Command Sequence

1. Open Muesli and click **Settings** in the sidebar.
2. Choose **General** at the top of Settings.
3. Read the **iCloud Sync** section.
4. Click **Set up sync**.
5. Close the window that opens with its close button.
6. Read the **iCloud Sync** section again.
7. Click **Meetings** in the sidebar and rest the pointer on the cloud button next to the page title.

### Expected Signals

- Step 3: the section shows **Sync with iPhone or iPad**, the note **Set up private iCloud text sync.** and a **Set up sync** button. No **Last synced:** line appears.
- Step 4: a window titled **Connect iPhone or iPad** opens.
- Step 6: the section still shows **Set up private iCloud text sync.** and **Set up sync**. It adds no error text.
- Step 7: the tooltip of the cloud button reads **Set up iCloud sync**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the section offers **Set up sync** with the note **Set up private iCloud text sync.** and no sync time or error appears at any point.
- FAIL when the section replaces **Set up sync** with **Sync now**, adds a **Last synced:** line or reports an error.

### Failure Triage

1. Check that **Settings** is on the **General** pane, because the section is not on the **Meetings** pane.
2. Quit and reopen Muesli and read the section again, because the app decides its sync state at launch.
3. Check that the cloud button tooltip reads **Set up iCloud sync** and not **Sync now**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the iCloud Sync section is missing from General.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/icloud-sync.md`](../../feature-catalog/export-and-hooks/icloud-sync.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-180
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/icloud-sync.md`
