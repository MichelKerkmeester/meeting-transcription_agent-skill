---
title: "Insights"
description: "The Insights screen shows dictation totals, daily activity, streaks, usage rankings and word clouds for a selected time range."
trigger_phrases:
  - "insights"
  - "word cloud"
  - "streaks"
  - "dictation statistics"
  - "activity heatmap"
version: 1.0.0.0
---

# Insights

## 1. OVERVIEW

The Insights screen shows dictation totals, daily activity, streaks, usage rankings and word clouds for a selected time range.

A person opens it from a figure in the gray line under the search field of the Timeline or Dictations screen. The header reads "INSIGHTS" and "Private and on-device".

---

## 2. HOW IT WORKS

The header holds a back button, the range picker, a refresh button and a "Share" button. The picker switches between "30 days", "90 days", "12 months" and "All time". A refresh of the same range keeps the old snapshot visible while the refresh button shows a spinner. A range change clears the snapshot. The first successful load scrolls once to the requested section.

The hero panel shows all-time dictation words, meeting words, meetings, dictation pace, current streak and longest streak. The "DAILY ACTIVITY" heatmap switches between "Dictated" words and recorded "Meetings", and a hover shows the count and date for a cell. The "YOUR DICTATION HABITS" panel ranks models and apps and shows sessions and words for each.

The "DICTATIONS AND MEETINGS" panel splits the selected range into dictated and meeting words and lists dictation sessions, completed meetings, dictation pace and active days. "STREAKS" shows the current streak, the longest streak and active days in the period. A Cotypist panel appears only when Cotypist accepted suggestions in the range. "MOST-USED WORDS" draws one word cloud for dictations and one for meetings. A "Curiosities" disclosure loads the median English stretch before a language switch.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/insights-view.swift` | Handler | line 9: InsightsView declares the screen and its panels |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `insightsSnapshot` loads the data off the main actor and `closeInsights` returns to the previous tab |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `insightsSnapshot` builds totals, daily activity, streaks and top words |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | `InsightsSnapshot` and `InsightsRange` define the snapshot |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Renders the screen for the Insights tab |
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | The sidebar tab is labeled "Insights" |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Handler | `ActivityStatsLine` figures call `onSelect` to open a section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/insights-tests.swift` | Automated test | Checks snapshot ranges, heatmap layout, word analysis and share rendering |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/insights.md`
- Origin: upstream

Related references:
- [insights-share.md](insights-share.md) - Shares the snapshot as an image
- [insights-word-analysis.md](insights-word-analysis.md) - Builds the words in the word clouds
