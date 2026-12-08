---
title: "MUE-147 -- Insights word analysis"
description: "This scenario checks Insights word analysis for MUE-147: the meeting cloud keeps the fixture content words and drops speaker labels, and a Dutch question still reaches the fixture meeting."
version: 1.0.0.0
---

# MUE-147 -- Insights word analysis

---

## 1. OVERVIEW

This scenario checks the two word clouds on the Insights screen, which count the words of dictations and meeting transcripts after dropping stop words, single letters and speaker labels. It then asks a Dutch question in chat, which is where the analyzer's language lists are used a second time to drop a question's own filler words before retrieval. The words a person reads in those clouds, and the meeting an answer cites, are the only visible part of the analysis.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key

Preconditions:
- Muesli is installed and open.
- The fixture recording exists in the library and its meeting shows **Completed**, so its transcript is stored.
- A cloud meeting AI provider with a key is configured in settings, so **Chat** can answer.
- A dictation exists that holds the word `lantern`.
- The range picker is left at its default **90 days**.
- The fixture recording and that dictation are the only records inside the range, so the clouds are built from them alone.

- Feature ID: MUE-147
- Feature Name: Insights word analysis
- Scenario Objective: The meeting cloud carries the fixture content words and no label, and the Dutch question is answered from the fixture meeting.
- Exact Prompt: `I want to see which words come up most in my meetings and then ask about them in Dutch.`

### Exact Command Sequence

1. Open Muesli, click **Timeline** in the sidebar and click the **words dictated** card.
2. Scroll to **MOST-USED WORDS** and read the **MEETINGS** cloud.
3. Look for the fixture words and for any speaker label.
4. Point at `kestrelite` in the cloud.
5. Click **Back to Timeline**, then click **Chat** in the sidebar.
6. Type `@` into the composer and choose the fixture meeting from the list.
7. Type `Wat is het besluit over de Kestrelite frames?` and press Return.
8. Read the answer and the source card under it.

### Expected Signals

- Step 1: the Insights screen opens with **INSIGHTS** in its header.
- Step 2: the panel is titled **MOST-USED WORDS** with a **DICTATIONS** cloud on the left and a **MEETINGS** cloud on the right.
- Step 3: `kestrelite`, `frame`, `lantern` and `south` appear in the **MEETINGS** cloud, which shows a plural as its singular, and the word `speaker` does not appear in either cloud.
- Step 4: a tooltip gives the number of times that word was used.
- Step 5: the chat page opens with the composer at the bottom, below the words `What’s on your mind? Type / for skills.`
- Step 6: a chip naming the fixture meeting appears above the composer.
- Step 7: the question appears as a sent message and an answer follows after a short wait.
- Step 8: open the source list under the answer and click one passage. The card that opens has the button **Open in meeting**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting cloud holds the fixture content words with no label and the Dutch question is answered from the fixture meeting.
- FAIL when a speaker label appears in a cloud, a fixture content word is missing or the answer cites a meeting that does not hold the fixture words.

### Failure Triage

1. Click the refresh button in the Insights header, because a new recording reaches the clouds only when the snapshot reloads.
2. Click **All time** in the range picker, because the default range may not cover the fixture recording.
3. Check that the fixture meeting shows **Completed** and has a transcript, because a cloud counts a finished transcript only.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting AI provider is configured, so **Chat** cannot answer.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/insights-word-analysis.md`](../../feature-catalog/search-and-insights/insights-word-analysis.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-147
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/insights-word-analysis.md`
