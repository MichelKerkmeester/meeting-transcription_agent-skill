---
title: "MUE-213 -- Onboarding permission gate"
description: "This scenario checks Onboarding permission gate for MUE-213: the permission step asks for one system permission at a time, keeps the primary button disabled until the last one is granted and lets Set up later end setup without it."
version: 1.0.0.0
---

# MUE-213 -- Onboarding permission gate

---

## 1. OVERVIEW

This scenario checks the permission step of setup with the **Dictation** use case: one permission at a time, a counter, a button that follows the macOS prompt and a primary button that cannot be pressed while access is still missing. It also checks the escape hatch, because a user who will not grant access has to be able to finish setup. The gate is the only thing standing between a new user and a dictation shortcut that silently does nothing.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Setup has not been finished on this Mac, so the setup window still opens in place of the dashboard.
- Microphone access is not granted to this muesli copy yet, so macOS still shows its prompt at step 5.
- The transcription model on the first card of the model step is already on disk, so that step offers **Continue** rather than **Download & Continue**.
- No meeting is recording and no dictation is running.

- Feature ID: MUE-213
- Feature Name: Onboarding permission gate
- Scenario Objective: Grant the microphone permission inside setup and check that the gate keeps the primary button disabled while the other permissions are still missing.
- Exact Prompt: `I want to see how muesli asks for microphone access before it lets me continue setup.`

### Exact Command Sequence

1. Start Muesli and type `Captain Teasel` into **Enter your name**.
2. Click the **Dictation** card and then click **Continue**.
3. On **Choose your transcription model** click the button that reads **Continue**, then click **Continue** on the **Dictation Shortcut** step.
4. Look at the permission step and read its title and the counter above it.
5. Click **Grant Permission** and allow the macOS prompt that appears.
6. Wait until the title changes and the counter counts up.
7. Check that the primary button cannot be pressed, then click **Set up later**.
8. Look at the window that opens.

### Expected Signals

- Step 2: the window shows **Choose your transcription model**.
- Step 3: the window shows **Dictation Shortcut** and, after its **Continue**, the permission step.
- Step 4: the title reads **Microphone** with the line **Record audio for voice notes, dictation, and meetings**, the counter reads `Permission 1 of 3` and the primary button cannot be pressed.
- Step 5: a macOS dialog asks for microphone access, and the button under the title turns to **Open Settings** while it is open.
- Step 6: **Granted** shows briefly with a check mark, then the title reads **Accessibility** with **Paste transcribed text into other apps** and the counter reads `Permission 2 of 3`.
- Step 7: the line **You can set up permissions later in Settings. Features that need access stay unavailable until you allow them.** is on screen, the primary button still cannot be pressed and **Set up later** can.
- Step 8: the setup window closes and the dashboard opens with **Timeline** highlighted in the sidebar.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the step shows one title and a counter per permission, the primary button stays disabled while access is missing, and **Set up later** ends setup with the dashboard open.
- FAIL when the primary button can be pressed while a permission is missing, the title stays on **Microphone** after the prompt is allowed, or **Set up later** leaves the setup window open.

### Failure Triage

1. Check whether microphone access was already granted to this copy, because then step 4 starts on **Accessibility** and the counter counts from one for a different title.
2. Give the one second permission poll a moment before judging the title.
3. Check that muesli is in front when the macOS prompt appears, because a prompt behind another window looks like missing access.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example microphone access is already granted to this copy, so the prompt never appears.
- Undo: Nothing to undo. The run leaves setup finished on this Mac, so use a spare macOS account when you need to run it again.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/onboarding-permissions.md`](../../feature-catalog/app-shell/onboarding-permissions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-213
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/onboarding-permissions.md`
