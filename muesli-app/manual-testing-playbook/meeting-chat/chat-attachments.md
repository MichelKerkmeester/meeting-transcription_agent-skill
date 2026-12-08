---
title: "MUE-115 -- Chat attachments"
description: "This scenario checks Chat attachments for MUE-115: a picked file shows one chip with its name and size and the original stays where it is."
version: 1.0.0.0
---

# MUE-115 -- Chat attachments

---

## 1. OVERVIEW

This scenario checks that the paperclip in the Chat composer adds a file as one chip with its name, kind and size, that picking the same file twice fills one slot only and that the x on the chip puts the composer back. Nothing is sent, so no model answer and no network are needed. The composer is the only place that changes, and the file on the Desktop is left untouched.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- Screenshots are saved as files to the Desktop, not to the clipboard.
- No file is attached to the composer on the Chat screen.

- Feature ID: MUE-115
- Feature Name: Chat attachments
- Scenario Objective: One picked file shows one chip with its name, kind and size, a second pick of the same file adds no chip and the x removes it.
- Exact Prompt: `I want to attach a file to my question and check that the original stays where it is.`

### Exact Command Sequence

1. Press Shift-Command-4, then press Space, then click the Muesli window. A screenshot file is saved to the Desktop.
2. Click **Chat** in the sidebar.
3. Click **New chat** in the header.
4. Click the paperclip button in the composer footer. Its help text reads **Attach images, PDFs, Markdown or text without copying the originals**.
5. Choose the screenshot you just took in the file panel and confirm the panel.
6. Click the paperclip again and choose the same screenshot once more.
7. Click the small x on the chip.

### Expected Signals

- Step 1: a new file appears on the Desktop.
- Step 4: a file panel opens and offers the images, PDFs, Markdown and text files on this Mac.
- Step 5: one chip shows the file name with a small preview, the word **Image** and the size, a short line reads **Checking attachments…** while it is prepared, and a note under the composer says the originals stay in place.
- Step 6: there is still exactly one chip.
- Step 7: the chip and the note are gone and the composer is empty.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when one picked file shows one chip with its name, kind and size, a second pick of the same file adds no second chip and the x removes the chip.
- FAIL when the chip shows no name or no size, when the same file fills two chips, or when the x leaves the chip in place.

### Failure Triage

1. Check the size of the screenshot in the Finder. A file over the limit is refused with a message about the size.
2. Pick a different file and check whether it fills a second chip.
3. Click **New chat** and check whether the composer starts empty again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the screenshot is larger than the attachment limit.
- Undo: click the x on the chip if it is still there and delete the screenshot from the Desktop.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-attachments.md`](../../feature-catalog/meeting-chat/chat-attachments.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-115
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-attachments.md`
