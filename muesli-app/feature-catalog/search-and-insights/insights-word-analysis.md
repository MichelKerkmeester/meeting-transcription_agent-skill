---
title: "Insights word analysis"
description: "The insights word analyzer counts word frequencies in dictations and meeting transcripts and drops stop words for the detected language."
trigger_phrases:
  - "insights word analysis"
  - "word frequencies"
  - "stop words"
  - "dutch stop words"
  - "meeting word analysis"
version: 1.0.0.0
---

# Insights word analysis

## 1. OVERVIEW

The insights word analyzer counts word frequencies in dictations and meeting transcripts and drops stop words for the detected language.

The Insights screen uses the result for its word clouds. In this fork, `InsightsWordAnalyzer.queryStopWords` also exposes the language lists to meeting chat, including the Dutch list, so a Dutch question drops its own question words before retrieval.

---

## 2. HOW IT WORKS

`frequencies` in `InsightsWordAnalyzer` tokenizes text with `NLTokenizer`, lowercases each token with the detected language and trims punctuation and symbols. It drops single-character words, words without a letter and words with a digit. Each kept token is lemmatized with `NLTagger`, and the analyzer counts the lemma or the original word.

The analyzer detects the dominant language with `NLLanguageRecognizer` and applies that language's stop word list. Lists exist for English, Spanish, French, German, Dutch, Italian, Portuguese and Hindi. `ranked` sorts by count descending with the word as the tie breaker. `frequencies` returns at most the requested limit.

`meetingFrequencies` first removes speaker labels and bracketed transcript annotations through `cleanedMeetingTranscript`. `DictationStore` calls `accumulate` for dictations and `accumulateMeetingTranscript` for meetings when it rebuilds the insights cache. `queryStopWords` removes the English fillers from the English list, adds contractions and exposes the lists to meeting chat. `populate` in `ChatHistorySQL` writes `queryStopWords` into a `stop_words` table for model queries.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/insights-word-analyzer.swift` | Shared | line 7: InsightsWordAnalyzer declares the analyzer, stop word table and query lists |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | Calls `accumulate` and `accumulateMeetingTranscript` while it rebuilds the insights cache |
| `native/muesli-native/sources/muesli-core/meeting-chat-retrieval.swift` | Shared | `questionStopWords` adds the detected language's list to its English core set |
| `native/muesli-native/sources/muesli-native-app/chat-history-sql.swift` | Shared | `populate` writes `queryStopWords` into the `stop_words` table |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/insights-tests.swift` | Automated test | Checks stop word removal, Dutch function words, Unicode tokens and meeting label cleanup |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/insights-word-analysis.md`
- Origin: fork-changed (meeting-chat-excerpt-cap-and-stop-words)

Related references:
- [insights.md](insights.md) - Renders the word clouds
- [word-analytics.md](word-analytics.md) - Counts dictated words for telemetry
