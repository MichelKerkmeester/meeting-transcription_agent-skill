---
title: "MUE-145 -- Share insights"
description: "This scenario checks Share insights for MUE-145: the card repeats the Insights numbers and both copy and save report a confirmation."
version: 1.0.0.0
---

# MUE-145 -- Share insights

---

## 1. OVERVIEW

This scenario checks that the share sheet draws the current insights snapshot as a card, that copying reports a confirmation and that saving writes a PNG of the fixed size 1200 by 630. The card is the one image a person can hand to someone else, so it must carry the same numbers as the screen and no transcript.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording exists in the library and its meeting shows **Completed**.
- A dictation exists that holds the word `lantern`.

- Feature ID: MUE-145
- Feature Name: Share insights
- Scenario Objective: The share card repeats the Insights figures and both actions confirm themselves.
- Exact Prompt: `I want to save a picture of my activity numbers to show someone.`

### Exact Command Sequence

1. Open Muesli and click **Timeline** in the sidebar.
2. Click the **words dictated** card, then find the panel titled **DICTATIONS AND MEETINGS** and read the number beside **Dictated words**.
3. Scroll back to the top and click **Share**.
4. Read the sheet header, the subtitle and the card.
5. Click **Copy Image**.
6. Click **Save PNG** and save the file into a folder you choose.
7. Open the saved file in Finder and read its size.
8. Click **Done**.

### Expected Signals

- Step 3: a sheet opens over the Insights screen with a wide dark card in the middle and three buttons beneath it.
- Step 4: the header reads **Share your activity** with **A private snapshot with no transcripts or account details** beneath it, and the card shows **WORDS DICTATED** with the number from step 2 plus a row with **MEETINGS**, **DICTATION WPM**, **CURRENT STREAK** and **LONGEST STREAK**.
- Step 5: **Copied** appears to the right of the buttons and fades after about two seconds.
- Step 6: the save sheet proposes a name that begins with `muesli activity` and after saving **Saved** appears and fades.
- Step 7: the file is a PNG and its dimensions read 1200 by 630.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card repeats the Insights figures and both copy and save report their confirmation.
- FAIL when the preview stays a placeholder, no confirmation appears or the saved image has another size or no PNG content.

### Failure Triage

1. Wait a moment before clicking, because the three buttons stay disabled until the card has been drawn.
2. Click **Back to Timeline**, open Insights again and retry, because **Share** is disabled until a snapshot has loaded.
3. Save into a folder you own, because a protected folder makes the write fail and the sheet then reports that the image could not be saved.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the library has no history so **Share** stays disabled.
- Undo: delete the saved PNG from the folder you chose.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/insights-share.md`](../../feature-catalog/search-and-insights/insights-share.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-145
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/insights-share.md`
