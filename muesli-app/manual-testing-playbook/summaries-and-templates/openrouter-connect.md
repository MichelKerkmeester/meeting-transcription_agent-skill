---
title: "MUE-097 -- Connect OpenRouter"
description: "This scenario checks Connect OpenRouter for MUE-097: a typed OpenRouter key turns the Account row into Connected and Disconnect removes the local copy again"
version: 1.0.0.0
---

# MUE-097 -- Connect OpenRouter

---

## 1. OVERVIEW

This scenario checks the manual key path of the **Account** row in **Meeting Summaries** when OpenRouter is the summary backend. It saves a typed key, reads the connected state and disconnects again. The browser sign-in is not walked here, because the typed key reaches the same stored credential without a second account flow.

---

## 2. SCENARIO CONTRACT

Needs: api-key

Preconditions:
- Muesli is installed and open.
- An OpenRouter API key is at hand.
- muesli holds no OpenRouter key, so the **Account** row shows **Connect OpenRouter** once OpenRouter is the backend.
- The service named in the **Summary backend** pop-up is written down for Undo.

- Feature ID: MUE-097
- Feature Name: Connect OpenRouter
- Scenario Objective: A typed **OpenRouter** key turns the **Account** row into **Connected** with **Manage key** and **Disconnect**, then **Disconnect** clears it again.
- Exact Prompt: `I want to connect muesli to OpenRouter with my own key and then remove it again.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Meetings** at the top of the Settings window.
3. Click the **Summary backend** pop-up and choose **OpenRouter**.
4. Click **Enter API key manually** in the **Account** row.
5. Paste the key into the empty field and click **Save**.
6. Read the **Account** row.

### Expected Signals

- Step 3: the **Account** row appears with **Connect OpenRouter**.
- Step 4: a key field and a **Save** button appear and the link now reads **Cancel manual key**.
- Step 5: **Save** stays unavailable until the field holds text.
- Step 6: the row shows **Connected** with **Manage key** and **Disconnect**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Account** row shows **Connected** with **Manage key** and **Disconnect** after **Save** and no error note appears
- FAIL when the row still offers **Connect OpenRouter** after **Save** or an error note appears under it

### Failure Triage

1. Click **Enter API key manually** again and check that the field holds the whole key without a leading space, then click **Save**.
2. Click **Manage key** and check on the OpenRouter key page that the key is still active.
3. Quit and reopen muesli and read the **Account** row again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenRouter key is held.
- Undo: click **Disconnect** in the **Account** row, then choose the noted service in the **Summary backend** pop-up.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/openrouter-connect.md`](../../feature-catalog/summaries-and-templates/openrouter-connect.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-097
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/openrouter-connect.md`
