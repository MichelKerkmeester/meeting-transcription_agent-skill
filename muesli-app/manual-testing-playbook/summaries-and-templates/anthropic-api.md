---
title: "MUE-109 -- Anthropic API summaries"
description: "This scenario checks Anthropic API summaries for MUE-109: a saved meeting gets new notes from the Anthropic Messages API with a saved key."
version: 1.0.0.0
---

# MUE-109 -- Anthropic API summaries

---

## 1. OVERVIEW

This scenario selects Anthropic as the summary backend, saves an API key and regenerates the notes of a saved meeting. It checks that the key state and the Anthropic model rows appear in Settings and that a run replaces the placeholder notes with a generated summary.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key

Preconditions:
- Muesli is installed and open.
- No Anthropic API key is stored in Muesli, so the **API Key** row reads **No API key configured** when **Anthropic** is selected.
- An Anthropic API key is at hand.
- This Mac has a working network connection.
- A fixture recording of the Lantern Orchard script, recorded through the app, is in the library with generated notes.

- Feature ID: MUE-109
- Feature Name: Anthropic API summaries
- Scenario Objective: A saved meeting receives new notes through the Anthropic Messages API after the key is saved.
- Exact Prompt: `I want to regenerate my meeting notes with my Anthropic API key.`

### Exact Command Sequence

1. Note the current **Summary backend** value. Click **Settings**, choose **Meetings**, set **Summary backend** to **Anthropic** and note the **Model** value that appears.
2. Click **API Key**, paste the key and press Tab.
3. Choose **Claude Sonnet 5.5 (default)** in the **Model** menu and check the rows under it.
4. Open the fixture recording.
5. Click the ellipsis for **More actions**, choose **Edit Notes**, replace all notes with `Anthropic check` and click **Done**.
6. Click the ellipsis for **More actions**, open **Re-summarize** and choose **Anthropic** > **Claude Sonnet 5.5 (default)**.
7. Wait for the spinner with **Summarizing meeting** to stop.

### Expected Signals

- Step 2: **Key configured** appears in the **Meeting Summaries** section.
- Step 3: the **Model** menu reads **Claude Sonnet 5.5 (default)** and the **Custom model ID** and **Workspace ID** rows are visible.
- Step 5: the notes area shows only `Anthropic check`.
- Step 6: the spinner appears.
- Step 7: the notes show a generated summary with several sections instead of only the single line.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the notes become a generated summary with several sections instead of only the placeholder line and no **Couldn't Save Summary** alert appears.
- FAIL when the **Anthropic** option is missing from **Summary backend**, the key never shows **Key configured**, the run leaves only `Anthropic check` or an error alert appears.

### Failure Triage

1. Check that the key was pasted into the **API Key** field and that **Key configured** appears.
2. Reopen the meeting and try **Claude Sonnet 5.5 (default)** once more.
3. Set **Summary backend** to another provider that is configured and re-summarize once, to check whether the summary path works at all.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Anthropic key is held.
- Undo: Set the **Model** value back to the noted Anthropic value, then set **Summary backend** back to the noted value. Clear the **API Key** field. Delete the fixture meeting.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/anthropic-api.md`](../../feature-catalog/summaries-and-templates/anthropic-api.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-109
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/anthropic-api.md`
