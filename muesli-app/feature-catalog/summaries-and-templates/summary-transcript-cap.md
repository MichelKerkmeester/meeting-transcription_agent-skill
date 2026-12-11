---
title: "Transcript length guard"
description: "The transcript cap keeps a long meeting transcript inside a character limit and names the characters that were left out."
trigger_phrases:
  - "transcript length guard"
  - "summary transcript cap"
  - "meeting_summary_max_transcript_characters"
  - "cap the transcript for a summary"
version: 1.0.0.0
---

# Transcript length guard

## 1. OVERVIEW

The transcript cap keeps a long meeting transcript inside a character limit and names the characters that were left out.

In this fork the `meeting_summary_max_transcript_characters` key sets the limit for every summary request. A user sets it in `config.json` in the support folder.

---

## 2. HOW IT WORKS

`summarize` passes `meetingSummaryMaxTranscriptCharacters` to `transcriptCap` before the first request, and it prints one line to stderr when characters are dropped. A limit of zero or less sends the whole transcript. A limit below `minimumTranscriptCap` is raised to that value.

When the transcript is longer than the limit, the function keeps the start and the end and joins them with one marker line that states how many characters were left out. The head takes 60 percent of the space that the marker leaves, and the tail takes the rest. The marker counts against the limit, so the returned text stays inside it.

`notesWithCapNotice` then appends a blockquote line that starts with "> Summary made from a capped transcript:" and states how many characters were not sent. It removes an older notice of the same kind first, so the notes carry one notice.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | line 253: transcriptCap cuts the transcript and counts the omitted characters |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2402: meetingSummaryMaxTranscriptCharacters declares the key and its decoding |
| `native/muesli-native/sources/muesli-native-app/config-store.swift` | Shared | Reads and writes `config.json` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-summary-client-tests.swift` | Automated test | Checks the head and tail split, the minimum limit, the marker count and the closing notice |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks that the key round trips through the stored config |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/summary-transcript-cap.md`
- Origin: fork-added (summary-output-language-and-length-guard)

Related references:
- [summary-output-language.md](summary-output-language.md) - Summary output language
- [summary-retries.md](summary-retries.md) - Summary retries
