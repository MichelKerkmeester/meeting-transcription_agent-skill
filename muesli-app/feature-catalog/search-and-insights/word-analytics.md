---
title: "Word analytics"
description: "Word analytics counts the words in local dictations and sends baseline and daily word totals to telemetry when analytics consent is present."
trigger_phrases:
  - "word analytics"
  - "dictation word count"
  - "word count telemetry"
  - "baseline word batch"
  - "daily word batch"
version: 1.0.0.0
---

# Word analytics

## 1. OVERVIEW

Word analytics counts the words in local dictations and sends baseline and daily word totals to telemetry when analytics consent is present.

It runs in the background after launch. The "Disable anonymous analytics" setting stops the batches.

---

## 2. HOW IT WORKS

`start` in `MuesliController` calls `DictationWordAnalytics.shared.start` with the database URL and a state file in the support folder. `onLocalDictationWords` calls `record` after a local dictation saves. The worker keeps a pending count in memory and persists `DictationWordState` to the state file.

On the first enabled launch, `start` reads `localDictationWordBaseline` once and queues a `baseline` batch that covers the existing local dictations, but only while the consent token is `legacy` and the word count is above zero. Any other token marks the baseline as attempted without a batch. Later saves add to the pending count. `flush` sends one `daily` batch when the day number changes. A timer in `start` calls `flush` every 60 seconds. The worker writes the state before it calls the sink, so a restart does not send the same batch again.

The sink is `sendWordBatch`, which emits a signal named `dictation.words_` followed by the batch kind, with the word count as the signal's value. The worker reads `MuesliTelemetry.privacy.consentToken`. A nil or changed token clears the pending count and blocks the baseline. `record` accepts at most 256 queued calls, and a corrupt or unknown state file stops the worker instead of replaying a baseline.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictation-word-analytics.swift` | Shared | line 49: DictationWordAnalytics declares the worker and its persisted state |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Starts the worker and forwards local dictation word counts |
| `native/muesli-native/sources/muesli-native-app/telemetry-privacy.swift` | Shared | `sendWordBatch` emits the batch and `consentToken` gates it |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | "Disable anonymous analytics" calls `setAnonymousAnalyticsDisabled` |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `localDictationWordBaseline` reads the starting word total |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-word-analytics-tests.swift` | Automated test | Checks baseline, daily deltas, consent changes and a corrupt checkpoint |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/word-analytics.md`
- Origin: upstream

Related references:
- [insights.md](insights.md) - Shows on-device activity totals
- [insights-word-analysis.md](insights-word-analysis.md) - Counts the frequent words in transcripts
