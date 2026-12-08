---
title: "MUE-119 -- Export a chat answer"
description: "This scenario checks Export a chat answer for MUE-119: the clipboard holds the answer alone and the saved Markdown file adds the question, the provider, the model and the numbered sources."
version: 1.0.0.0
---

# MUE-119 -- Export a chat answer

---

## 1. OVERVIEW

This scenario checks what leaves the Chat screen: the clipboard and a saved Markdown file. Copy takes the answer text alone, while the export adds the question, the provider with its model and the numbered source list. The two draft entries in the same menu appear only after an answer carries an edited draft, which this run does not create.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A meeting AI provider answers: open **Settings**, choose **Meetings** and check that **Summary backend** names a provider that is signed in or keyed.
- The fixture recording of the fixture script is in the library.
- TextEdit is closed, so the paste lands in a new document.

- Feature ID: MUE-119
- Feature Name: Export a chat answer
- Scenario Objective: The clipboard keeps the answer alone and the exported Markdown file keeps the question, the provider, the model and the numbered sources.
- Exact Prompt: `I want to copy one answer and also save it as a file with its sources.`

### Exact Command Sequence

1. Click **Chat** in the sidebar and then click **New chat**.
2. Click the scope button in the composer.
3. In the **Meeting context** sheet choose **Specific meetings**, tick the fixture recording and click **Apply**.
4. Type `What is the budget for the Velmoor lanterns?` into the composer and press Return.
5. Wait until the answer and its source line are shown.
6. Move the pointer under the answer and click **Copy**.
7. Open TextEdit, make a new document and paste.
8. Back in Muesli click **Export**, choose **Export answer…**, choose **Markdown** in the **Format:** popup, pick a folder and save.

### Expected Signals

- Step 5: the answer gives the budget figure of the recording and a source line under it counts the meetings and the passages.
- Step 6: the button label changes to **Copied** for a moment.
- Step 7: the pasted text holds the answer alone, with numbers in square brackets where references were, and no source list.
- Step 8: the app writes the file and opens it. The file starts with a title, then the question, then the provider and the model, and carries a sources section that repeats each number with its title and date.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the clipboard holds the answer without a source list and the saved Markdown file holds the question, the provider, the model and the numbered sources
- FAIL when the pasted text carries a source list, or the saved file lacks the question or the numbered sources, or the copy button never shows **Copied**

### Failure Triage

1. Check the **Format:** popup in the save panel. A file with a `.md` name that opens as a PDF means the PDF entry was left selected.
2. Open the saved file again from the folder and check for the sources section.
3. Copy again and paste into a new TextEdit document, to rule out an older clipboard entry.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting AI provider is connected.
- Undo: Close the TextEdit document without saving. Drag the exported file to the Trash. Delete the chat from **Conversations** with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-export.md`](../../feature-catalog/meeting-chat/chat-export.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-119
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-export.md`
