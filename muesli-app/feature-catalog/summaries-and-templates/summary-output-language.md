---
title: "Summary output language"
description: "The meeting summary output language key adds one sentence to the template prompt so the model writes the notes in the chosen language."
trigger_phrases:
  - "summary output language"
  - "meeting summary language"
  - "meeting_summary_output_language"
  - "write meeting notes in another language"
version: 1.0.0.0
---

# Summary output language

## 1. OVERVIEW

The meeting summary output language key adds one sentence to the template prompt so the model writes the notes in the chosen language.

In this fork the `meeting_summary_output_language` key sets that language for every meeting summary. A user sets it in `config.json` in the support folder.

---

## 2. HOW IT WORKS

`ConfigStore` reads `AppConfig` from `config.json` in the support folder, where the key is spelled `meeting_summary_output_language`. The property on the config is `meetingSummaryOutputLanguage`. An empty value is the default and changes nothing.

The `summarize` function of `MeetingSummaryClient` passes the value to `templateSnapshot`. The function keeps the first 40 characters and trims them. It returns the template unchanged when nothing remains. Otherwise it copies the template and appends a sentence that starts with "Write the notes in" and ends with the language and a period.

`summaryInstructions` closes the system prompt with "Follow this note template exactly:" and the prompt of the snapshot, so the language sentence is the last instruction the model reads. The text goes in as written, so the user names the language themselves.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | line 241: templateSnapshot appends the language sentence to the template prompt |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2447: meetingSummaryOutputLanguage declares the key and its decoding |
| `native/muesli-native/sources/muesli-native-app/config-store.swift` | Shared | Reads and writes `config.json` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-summary-client-tests.swift` | Automated test | Checks the appended sentence, the trimming and the cut at forty characters |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks that the key round trips through the stored config |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/summary-output-language.md`
- Origin: fork-added (summary-output-language-and-length-guard)

Related references:
- [summary-transcript-cap.md](summary-transcript-cap.md) - Transcript length guard
- [meeting-summary.md](meeting-summary.md) - Meeting notes by a model
