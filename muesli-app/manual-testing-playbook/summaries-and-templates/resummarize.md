---
title: "MUE-107 -- Re-summarize a meeting"
description: "This scenario checks Re-summarize a meeting for MUE-107: a saved meeting keeps its stored template instructions when it is summarized again after the template text changes."
version: 1.0.0.0
---

# MUE-107 -- Re-summarize a meeting

---

## 1. OVERVIEW

This scenario applies a custom template to a saved meeting, then edits that template and re-summarizes the meeting. It checks that the new notes still follow the template instructions stored with the meeting. The missing stored template name that this fork also handles cannot be produced from the app, so the scenario tests the same saved prompt path through the template edit.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key

Preconditions:
- Muesli is installed and open.
- This Mac has a working network connection.
- A fixture recording of the Lantern Orchard script, recorded through the app, is in the library with generated notes.
- No custom template named `Lantern Recap` exists.
- No OpenAI API key is stored in Muesli, so the **API Key** row reads **No API key configured** when **OpenAI** is selected.
- An OpenAI API key is at hand.

- Feature ID: MUE-107
- Feature Name: Re-summarize a meeting
- Scenario Objective: A saved meeting keeps the template instructions it was summarized with after the template text is edited and the meeting is summarized again.
- Exact Prompt: `I want to summarize my saved meeting again and have it keep the template instructions it was saved with.`

### Exact Command Sequence

1. Note the current **Summary backend** value. Click **Settings**, choose **Meetings** and set **Summary backend** to **OpenAI**.
2. Click **API Key**, paste the key and press Tab. Under **Meeting Notes**, click **Manage Templates…**.
3. Click **New template**, type `Lantern Recap` in the **Name** field, type `Begin the notes with the exact line SNAPSHOT TEMPLATE.` in the **Prompt** field and click **Create template**. Click **Done**.
4. Open the fixture recording. Click the ellipsis for **More actions**, open the template menu and choose `Lantern Recap`.
5. Click the ellipsis for **More actions**, open **Apply Template** and choose **OpenAI** > **GPT-6.1 Sol (default)**. Wait for the spinner with **Summarizing meeting** to stop. The notes contain `SNAPSHOT TEMPLATE`.
6. Go to **Settings** > **Meetings** > **Manage Templates…**, click **Edit** on `Lantern Recap`, change the **Prompt** to `Begin the notes with the exact line EDITED TEMPLATE.` and click **Save changes**. Click **Done**.
7. Return to the fixture meeting. Click the ellipsis for **More actions**, choose **Edit Notes**, replace all notes with `Neutral notes` and click **Done**.
8. Click the ellipsis for **More actions**, open **Re-summarize** and choose **OpenAI** > **GPT-6.1 Sol (default)**. Wait for the spinner to stop.

### Expected Signals

- Step 2: **Key configured** appears in the **Meeting Summaries** section.
- Step 3: a `Lantern Recap` row appears with the marker prompt.
- Step 5: the notes contain `SNAPSHOT TEMPLATE`.
- Step 6: the row shows the new marker prompt.
- Step 7: the notes show only `Neutral notes`.
- Step 8: the notes contain `SNAPSHOT TEMPLATE` and do not contain `EDITED TEMPLATE`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the second summary keeps the stored template instructions, so the notes contain `SNAPSHOT TEMPLATE` and never `EDITED TEMPLATE`.
- FAIL when the second summary follows the edited template so the notes contain `EDITED TEMPLATE` or a **Couldn't Save Summary** alert appears.

### Failure Triage

1. Open **Manage Templates…** and check that the `Lantern Recap` prompt reads `Begin the notes with the exact line EDITED TEMPLATE.`
2. Open the fixture meeting, open **More actions** and check that the summary action reads **Re-summarize** and not **Apply Template**.
3. Click **Edit Notes** and check that the notes before step 8 contain `Neutral notes` and neither marker.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenAI key is held, so the missing stored template name case stays unchecked.
- Undo: Delete the fixture meeting. In **Manage Templates…**, delete `Lantern Recap`. Set **Summary backend** back to the noted value and clear the **API Key** field.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/resummarize.md`](../../feature-catalog/summaries-and-templates/resummarize.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-107
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/resummarize.md`
