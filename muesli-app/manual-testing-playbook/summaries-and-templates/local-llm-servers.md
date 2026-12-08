---
title: "MUE-099 -- Ollama and LM Studio servers"
description: "This scenario checks Ollama and LM Studio servers for MUE-099: the Ollama and LM Studio rows show their default server addresses and a re-summary reaches the local Ollama server"
version: 1.0.0.0
---

# MUE-099 -- Ollama and LM Studio servers

---

## 1. OVERVIEW

This scenario checks the **Ollama URL** and **LM Studio URL** rows in **Meeting Summaries** and one re-summary through the Ollama server on this Mac. The re-summary must finish without an alert and the notes must keep their template headings. A local server that is not running is the one thing that stops it.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- Ollama runs on this Mac and holds the `qwen3.5` model.
- A fixture recording is in the library. Record the fixture script through the app or use the fixture recording.
- The service named in the **Summary backend** pop-up is written down for Undo.

- Feature ID: MUE-099
- Feature Name: Ollama and LM Studio servers
- Scenario Objective: Both local server rows show their defaults and a re-summary of the fixture recording with **Ollama** finishes without an alert.
- Exact Prompt: `I want to send meeting notes to the Ollama server on my Mac and see the notes it writes.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Meetings** at the top of the Settings window.
3. Choose **Ollama** in the **Summary backend** pop-up and read the two rows under it.
4. Choose **LM Studio** in the **Summary backend** pop-up and read the two rows under it.
5. Choose **Ollama** in the **Summary backend** pop-up, then click **Meetings** in the sidebar.
6. Open the fixture recording.
7. Click the button whose help reads **More actions**, point at **Re-summarize** and choose **Use Settings (Ollama)**.
8. Wait a few seconds, then read **Notes**.

### Expected Signals

- Step 3: **Ollama URL** shows `http://localhost:11434` and **Model** shows `qwen3.5`.
- Step 4: **LM Studio URL** shows `http://localhost:1234` and **Model** is empty with the placeholder `Select a loaded LM Studio model`.
- Step 7: the menu holds **Use Settings (Ollama)** and an **Ollama** submenu that reads **qwen3.5 (default)**.
- Step 8: no alert is on screen and the notes still show the template headings.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both URL rows show their defaults, the meeting menu offers **Use Settings (Ollama)** and the re-summary ends with the notes still under their template headings and no alert
- FAIL when a URL row is missing or shows another address, the menu lacks **Use Settings (Ollama)** or an alert named **Couldn't Save Summary** appears after the re-summary

### Failure Triage

1. Check that Ollama answers on this Mac and holds the `qwen3.5` model.
2. Read the **Ollama URL** row. If it was changed, type `http://localhost:11434` back into it and try again.
3. Open the meeting again and repeat the re-summarize once before reporting a failure.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Ollama is not running on this Mac with the `qwen3.5` model.
- Undo: choose the noted service in the **Summary backend** pop-up, then delete the fixture recording if you recorded it for this run: open it, click the button whose help reads **More actions** and choose **Delete Meeting**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/local-llm-servers.md`](../../feature-catalog/summaries-and-templates/local-llm-servers.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-099
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/local-llm-servers.md`
