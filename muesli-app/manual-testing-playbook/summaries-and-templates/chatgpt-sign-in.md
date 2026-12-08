---
title: "MUE-096 -- Sign in with ChatGPT"
description: "This scenario checks Sign in with ChatGPT for MUE-096: signing in to a ChatGPT account turns the Account row into Signed in and makes ChatGPT the summary backend"
version: 1.0.0.0
---

# MUE-096 -- Sign in with ChatGPT

---

## 1. OVERVIEW

This scenario checks the **Account** row of **Meeting Summaries** when ChatGPT is the summary backend and nobody is signed in. It signs in through the browser, reads the page that the local callback shows and then reads the row again. Signing out belongs to Undo, because it moves summaries to **OpenAI**.

---

## 2. SCENARIO CONTRACT

Needs: network-backend

Preconditions:
- Muesli is installed and open.
- The Mac is online and the default browser can open the ChatGPT sign-in page.
- muesli holds no ChatGPT sign-in, so the **Account** row shows **Sign in with ChatGPT** once ChatGPT is the backend.
- The service named in the **Summary backend** pop-up is written down for Undo.

- Feature ID: MUE-096
- Feature Name: Sign in with ChatGPT
- Scenario Objective: A successful browser sign-in turns the **Account** row into **Signed in** with a **Sign Out** button and leaves **ChatGPT** as the summary backend.
- Exact Prompt: `I want to sign in to my ChatGPT account so muesli can write meeting notes with it.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Click **Meetings** at the top of the Settings window.
3. Click the **Summary backend** pop-up and choose **ChatGPT**.
4. Click **Sign in with ChatGPT** in the **Account** row.
5. Sign in on the browser page and approve the request.
6. Read the browser page and return to muesli.
7. Read the **Account** row.
8. Click the muesli icon in the menu bar and open **Meetings Backend**.

### Expected Signals

- Step 3: the **Account** row appears with **Sign in with ChatGPT** and a **Model** row appears below it.
- Step 4: the row shows **Signing in...** and the browser opens.
- Step 6: the browser page reads **Signed in to muesli** and **You can close this window.**
- Step 7: the row shows **Signed in** with a **Sign Out** button.
- Step 8: **ChatGPT** carries a check mark.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the browser reaches the **Signed in to muesli** page and the **Account** row then shows **Signed in** with **Sign Out**, while **Meetings Backend** marks **ChatGPT**
- FAIL when the **Account** row still offers **Sign in with ChatGPT** after the browser page or an error note appears under the row

### Failure Triage

1. Read the error note under the row: a message about the callback port means another app holds it, so quit that app and click **Sign in with ChatGPT** again.
2. Check that the browser tab shows the page the button opened and not an older tab.
3. Click **Sign in with ChatGPT** again and approve once more before reporting a failure.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no ChatGPT account can be used for the sign-in.
- Undo: click **Sign Out** in the **Account** row, then choose the noted service in the **Summary backend** pop-up, because signing out moves summaries to **OpenAI**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/chatgpt-sign-in.md`](../../feature-catalog/summaries-and-templates/chatgpt-sign-in.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-096
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/chatgpt-sign-in.md`
