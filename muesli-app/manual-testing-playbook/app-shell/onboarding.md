---
title: "MUE-212 -- Onboarding"
description: "This scenario checks Onboarding for MUE-212: the setup window collects a name and a use case, counts one dot per step that the use case needs and opens the dashboard on Timeline when setup ends."
version: 1.0.0.0
---

# MUE-212 -- Onboarding

---

## 1. OVERVIEW

This scenario checks the setup window a new user meets on the first launch: the name field, the four use case cards, the dots that count the steps for the chosen use case and the buttons that finish setup. The step count is what a chosen use case changes, so it is the part that a broken order can silently lose. A user cannot open this window again once setup is done, so the run needs a Mac where setup has never finished.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and setup has not been finished on this Mac. Use a fresh install or a fresh macOS user account, because the app offers no way to run setup again.
- The transcription model on the first card of the model step is already on disk, so that step offers **Continue** rather than **Download & Continue**.
- No system permission is granted to this muesli copy yet, so the permission step waits for you and keeps **Set up later** on screen.
- No meeting is recording and no dictation is running.

- Feature ID: MUE-212
- Feature Name: Onboarding
- Scenario Objective: Setup counts five steps for a meetings user, offers **Continue** for a model already on disk, and ends on the **Timeline** page of the dashboard.
- Exact Prompt: `I am starting muesli for the first time and want setup for meeting notes without granting every permission now.`

### Exact Command Sequence

1. Start Muesli and look at the window that opens.
2. Type `Captain Teasel` into the **Enter your name** field.
3. Click the **Meetings** card, then click the **Dictation** card so that only **Meetings** stays selected.
4. Click **Continue**.
5. On **Choose your transcription model** click the button that reads **Continue**.
6. On the permission step click **Set up later**.
7. Look at the window that opens.

### Expected Signals

- Step 1: a dark window headed **Welcome to muesli** with the line **Local-first dictation and meeting transcription for macOS.**, the field **Enter your name**, the four cards **Voice Notes**, **Dictation**, **Meetings** and **Everything**, and a row of five dots at the bottom.
- Step 2: **Continue** changes from greyed out to clickable.
- Step 3: the **Meetings** card shows the selected outline.
- Step 4: the window shows **Choose your transcription model** and the **Back** button appears beside the primary button.
- Step 5: the primary button reads **Continue** rather than **Download & Continue**, and the window moves on to the permission step.
- Step 6: the setup window closes.
- Step 7: the dashboard opens with **Timeline** highlighted in the sidebar and the name `Captain Teasel` under the muesli title.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Meetings** choice gives five dots, the model step offers **Continue**, and **Set up later** ends setup with the dashboard on **Timeline**.
- FAIL when the dots do not number five for **Meetings**, the model step starts a download instead of offering **Continue**, or the dashboard opens on a page other than **Timeline**.

### Failure Triage

1. Check that setup really was unfinished before step 1, because a finished setup sends every window request to the dashboard.
2. Read the dots again: **Meetings** gives welcome, model, permissions, meeting summaries and calendar, so five.
3. Check whether the name field already held text, because a setup that was quit halfway saves the name and fills it before you type.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example setup is already finished on this Mac, so the setup window never opens.
- Undo: Nothing to undo. The run leaves setup finished, so use a spare macOS account when you need to run it again.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/onboarding.md`](../../feature-catalog/app-shell/onboarding.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-212
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/onboarding.md`
