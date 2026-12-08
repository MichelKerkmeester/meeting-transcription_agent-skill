---
title: "Contribution milestone prompt"
description: "The contribution milestone prompt asks for a GitHub star, a coffee or a social share after the dictation word total or the meeting total crosses a stored milestone."
trigger_phrases:
  - "contribution milestone prompt"
  - "milestone prompt"
  - "star on github prompt"
  - "word milestone"
  - "meeting milestone"
version: 1.0.0.0
---

# Contribution milestone prompt

## 1. OVERVIEW

The contribution milestone prompt asks for a GitHub star, a coffee or a social share after the dictation word total or the meeting total crosses a stored milestone.

The dashboard shows it as an alert after the history totals refresh. A person can act on one of the buttons or choose "Later".

---

## 2. HOW IT WORKS

`ContributionMilestonePolicy` sets `dictationWordInterval` to 1,000 and `meetingInterval` to 25. `refreshHistoryStats` reads the totals, and `refreshContributionMilestonePrompt` stores the resolved next milestone in `AppConfig` and builds a `ContributionMilestonePrompt` when the total has reached it. A prompt dismissed in this launch stays hidden until the next launch.

The alert title names the kind and the formatted count. `formatCount` in `ContributionSocialShare` groups the count with an English locale. The message asks for a GitHub star or a coffee, and a word milestone can also offer a social share.

The buttons appear only when their action is still open: "Star on GitHub", "Buy Me a Coffee", "Tweet about muesli" and "Post about muesli on LinkedIn". "Later" dismisses the alert. A button calls `openContributionMilestoneAction`, which opens the link or the social composer, records the click and suppresses the prompt for this launch. Word prompts stop after all four actions are recorded. Meeting prompts stop after the GitHub star and the coffee.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/contribution-milestone-prompt.swift` | Shared | line 33: ContributionMilestonePrompt declares the prompt model, policy and share text |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `refreshContributionMilestonePrompt` chooses the prompt and the action handlers record clicks |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Shows the alert and its buttons |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `AppConfig` stores the next milestone counts and clicked flags |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Holds `contributionMilestonePrompt` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/contribution-milestone-tests.swift` | Automated test | Checks milestone boundaries, prompt eligibility, dismissal, action gating and share text |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/contribution-milestone.md`
- Origin: upstream

Related references:
- [insights.md](insights.md) - Shows the totals that trigger the prompt
- [word-analytics.md](word-analytics.md) - Counts dictated words after a save
