---
title: "Summary retries"
description: "The summary retries setting decides how often muesli runs a failed meeting summary again before it reports the error."
trigger_phrases:
  - "summary retries"
  - "meeting summary retries"
  - "summary retry count"
  - "retry a failed meeting summary"
version: 1.0.0.0
---

# Summary retries

## 1. OVERVIEW

The summary retries setting decides how often muesli runs a failed meeting summary again before it reports the error.

A user meets it as the "Summary retries" number field in the "Meeting Notes" section of the "Meetings" pane of Settings. The field accepts zero retries, which turns automatic retries off.

---

## 2. HOW IT WORKS

The field shows `meetingSummaryRetryCount` after `MeetingSummaryRetryPolicy.clampedRetryCount` limits it to the accepted range. The range runs from 0 to `maximumRetryCount`, and the unit reads "retry" or "retries". A new config starts at `defaultRetryCount`.

`withSummaryRetries` on `MeetingSummaryClient` runs the summary in a loop. After a failure it calls `effectiveRetryCount`, which consults `shouldRetry`. Cancellation, a backend that is not configured and a permanent request failure end the loop at once. A local backend whose endpoint is unavailable ends it too. A local backend on Ollama or LM Studio gets at most one retry. The wait before an attempt comes from `retryDelay`, which doubles with each step and stops at its cap. The loop stops when the next wait would pass the time budget, and the original error reaches the app with its type and message intact.

`summarize` passes `meetingSummaryRetryCount` as the limit, and it passes `claudeCodeSummaryTimeBudget` when the backend is Claude Code. Each retry writes one log line with the attempt number and an error category.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | line 72: MeetingSummaryRetryPolicy decides which failures retry and how long to wait |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores the count and clamps it when the config is decoded |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Summary retries" number field |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-summary-client-tests.swift` | Automated test | Checks which failures retry, the retry counts and the log line |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/summary-retries.md`
- Origin: upstream

Related references:
- [meeting-summary.md](meeting-summary.md) - Meeting notes by a model
- [summary-reasoning.md](summary-reasoning.md) - Summary thinking level
