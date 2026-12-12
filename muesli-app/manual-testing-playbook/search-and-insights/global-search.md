---
title: "MUE-141 -- Global search panel"
description: "This scenario checks Global search panel for MUE-141: a two-word query finds the fixture meeting wherever its words sit, while the same words in quotes find nothing."
version: 1.0.0.0
---

# MUE-141 -- Global search panel

---

## 1. OVERVIEW

This scenario checks that the global search panel finds the fixture meeting from two words that sit far apart in its transcript, and that the same two words inside quote marks find nothing. It also checks that the command line search returns the same meeting for those two words. The panel is the one place that searches dictations, meetings, chats, recaps and screen history together.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording exists: record the fixture script through the app, or use an earlier fixture recording that is still in the library.
- The fixture meeting shows **Completed** in **Meetings**, so its transcript is stored.
- No other meeting or dictation in the library holds `Kestrelite` or `south`.

- Feature ID: MUE-141
- Feature Name: Global search panel
- Scenario Objective: A two-word query shows the fixture meeting in any word order and the same words in quotes show no match.
- Exact Prompt: `I want to find the meeting where we talked about the Kestrelite frames and the south path.`

### Exact Command Sequence

1. Open Muesli and click **Search** in the sidebar.
2. Type `Kestrelite south` into the field whose placeholder reads **Search all history…**.
3. Read the meeting row in the list.
4. Select the query text and replace it with `"Kestrelite south"`, typing both quote marks.
5. Select the query text and replace it with `Kestrelite`.
6. Close the panel with Escape.
7. Run `muesli-cli meetings search "Kestrelite south" --limit 5`.
8. Click **Search** in the sidebar again and type `Kestrelite`.
9. Press Command-K, read the panel, then press Escape and Return.
10. Read the meeting page.

### Expected Signals

- Step 1: a sheet opens over the dashboard with a scope menu that reads **All** right of the search field, the search field holds the keyboard focus, and the bottom bar reads **Search** with **Actions** and its **⌘** **K** key caps.
- Step 2: after a moment one row appears, selected, with the two-person meeting icon on its left.
- Step 3: the row is one line: the fixture meeting title, then an excerpt that holds `Kestrelite`, and the date in gray on the right.
- Step 4: the list is replaced by **No matches. Try another word or filter.**
- Step 5: the fixture meeting row is back.
- Step 7: exit status 0 and the `data` array holds one row with a non-empty `excerpt`.
- Step 8: the excerpt of the meeting row tints each matching word with a background fill while the rest of the line stays plain.
- Step 9: the action panel lists **Open** with the return key cap, then **Search in…** and **Date range…**; Escape closes it and Return closes the sheet and opens the meeting page.
- Step 10: the notes line that holds the word is highlighted, or the **Transcript** segment is selected with the find bar filled with `Kestrelite`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the two-word query shows the fixture meeting, the same words inside quote marks show no match and the command reports exit status 0 with a row in `data`.
- FAIL when the quoted query still lists the meeting, the unquoted two-word query misses a meeting that holds both words or the command prints an empty `data` array.

### Failure Triage

1. Wait two seconds and look again, because the panel waits 200 milliseconds before it searches.
2. Search `Kestrelite` alone and check that the fixture meeting appears, so the index holds the transcript.
3. Open the panel again with **⌘F**, check the scope menu reads **All** and repeat the quoted query in an empty field, so no old filter narrows it.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture meeting is not in the library.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/global-search.md`](../../feature-catalog/search-and-insights/global-search.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-141
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/global-search.md`
