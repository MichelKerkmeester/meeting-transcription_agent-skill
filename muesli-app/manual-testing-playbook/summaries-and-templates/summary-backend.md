---
title: "MUE-095 -- Meeting summary backend"
description: "This scenario checks Meeting summary backend for MUE-095: the Summary backend pop-up changes which service writes meeting notes and the menu bar offers the same list"
version: 1.0.0.0
---

# MUE-095 -- Meeting summary backend

---

## 1. OVERVIEW

This scenario checks the **Summary backend** pop-up in **Meeting Summaries** and that the menu bar offers the same list under **Meetings Backend**. Choosing a service must change the rows under the pop-up and mark the same service in the menu bar. No notes are written, so no account or server is needed.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The service named in the **Summary backend** pop-up is written down for Undo.

- Feature ID: MUE-095
- Feature Name: Meeting summary backend
- Scenario Objective: Choosing **Ollama** in the **Summary backend** pop-up shows the **Ollama** rows and marks **Ollama** in the **Meetings Backend** submenu.
- Exact Prompt: `I want to switch which service writes my meeting notes and see that the menu bar offers the same list.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Meetings** at the top of the Settings window.
3. Read the service named in the **Summary backend** pop-up and write it down for Undo.
4. Click the **Summary backend** pop-up and choose **Ollama**.
5. Read the rows below the pop-up.
6. Click the muesli icon in the menu bar and open **Meetings Backend**.

### Expected Signals

- Step 3: the pop-up shows one service name, for example **ChatGPT**.
- Step 4: the pop-up reads **Ollama**.
- Step 5: **Ollama URL** shows `http://localhost:11434` and **Model** shows `qwen3.5`.
- Step 6: the submenu lists the services and **Ollama** carries a check mark.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the pop-up reads **Ollama**, the section shows **Ollama URL** with `http://localhost:11434` and **Model** with `qwen3.5` and the menu bar submenu marks **Ollama**
- FAIL when the pop-up keeps the old service, **Ollama URL** or **Model** is missing or the menu bar submenu marks a service other than **Ollama**

### Failure Triage

1. Choose **Ollama** in the pop-up again and check whether the two rows appear.
2. Click the muesli icon in the menu bar and check that **Meetings Backend** sits above **Settings…**.
3. Quit and reopen muesli and check whether the pop-up still reads **Ollama**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the muesli icon is hidden by other menu bar items, so the submenu cannot be checked.
- Undo: choose the noted service in the **Summary backend** pop-up.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/summary-backend.md`](../../feature-catalog/summaries-and-templates/summary-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-095
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/summary-backend.md`
