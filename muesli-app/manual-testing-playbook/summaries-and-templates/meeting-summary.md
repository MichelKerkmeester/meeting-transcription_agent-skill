---
title: "MUE-094 -- Meeting notes by a model"
description: "This scenario checks Meeting notes by a model for MUE-094: a finished meeting recording shows model-written notes under Notes and the Meeting Summaries section offers a limit for the summary output"
version: 1.0.0.0
---

# MUE-094 -- Meeting notes by a model

---

## 1. OVERVIEW

This scenario checks that a finished meeting recording is turned into markdown notes by the chosen model and that the meeting shows those notes under **Notes**. It also checks the output limit that **Meeting Summaries** offers for the summary. Two more behaviours in this build, a capped transcript notice and a notes language, need settings that no muesli screen shows, so they stay untested.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, network-backend, api-key, permission

Preconditions:
- Muesli is installed and open and no meeting is recording.
- Microphone access is granted to muesli in System Settings.
- A meeting transcription model is downloaded and selected in Settings → **Meetings** → **Transcription**.
- In **Meeting Summaries**, the **Summary backend** reads **OpenAI** and its **API Key** row holds a working key.
- A post-meeting hook or an automatic export, if either is configured, also acts on the fixture recording. Leave both settings as they are.

- Feature ID: MUE-094
- Feature Name: Meeting notes by a model
- Scenario Objective: A finished fixture recording shows model-written notes under **Notes** and **Meeting Summaries** offers an output token limit for the summary.
- Exact Prompt: `I want to record a meeting and see the notes the model writes for it.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Press Command-K and read the **New meeting** row with its Command-N key cap. Then press Escape and press Command-N.
3. Read the fixture script aloud at a normal pace.
4. Click **Stop** in the meeting window.
5. Wait until the **Processing** chip is gone and the **Export** button appears.
6. Read the notes in the **Notes** segment.
7. Click **Settings** in the sidebar.
8. Click **Meetings** at the top of the Settings window, open **Advanced** under **Meeting Summaries** and read **Output token limit**.

### Expected Signals

- Step 2: the panel lists **New meeting** with a Command-N key cap and closes after Escape. After Command-N the meeting window opens with the title **Meeting** and a timer.
- Step 4: a chip under the title reads **Processing**.
- Step 5: the **Processing** chip is replaced by **Export** and the note editor is replaced by the finished notes.
- Step 6: the notes show headings and bullet lines and no line begins with `## Summary failed`.
- Step 8: **Output token limit** reads **No added limit (default)**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the finished meeting shows model-written notes with headings under **Notes** and **Advanced** in **Meeting Summaries** offers **Output token limit**
- FAIL when the meeting shows an empty **Notes** segment or notes that begin with `## Summary failed` after processing or **Meeting Summaries** has no **Output token limit** row under **Advanced**

### Failure Triage

1. Read the **Transcript** segment: an empty transcript means the microphone captured nothing.
2. Check that **Summary backend** still reads **OpenAI** and that its **API Key** row holds a key.
3. Open the summary menu on the meeting with the button whose help reads **More actions** and choose **Re-summarize** to try the notes once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenAI key is saved, so no notes are written.
- Undo: delete the fixture recording: open it, click the button whose help reads **More actions**, choose **Delete Meeting** and confirm with **Delete**. Leave **Summary backend** and **Output token limit** as they were.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/meeting-summary.md`](../../feature-catalog/summaries-and-templates/meeting-summary.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-094
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/meeting-summary.md`
