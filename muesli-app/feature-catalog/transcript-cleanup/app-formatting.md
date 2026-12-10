---
title: "Per-app dictation formatting"
description: "Dictated text takes the capitalization and the final period of the saved rule for the app that receives it."
trigger_phrases:
  - "per-app dictation formatting"
  - "formatting by app"
  - "lowercase dictation per app"
  - "app formatting rules"
version: 1.0.0.0
---

# Per-app dictation formatting

## 1. OVERVIEW

Dictated text takes the capitalization and the final period of the saved rule for the app that receives it.

A user sets the rules in the "App Formatting" section of the "Dictations" settings pane and meets the result in the app where the dictation lands.

---

## 2. HOW IT WORKS

`DictationAppFormatting` holds a letter case and a final period choice. `letterCase` keeps the original case or lowercases the whole text. `finalPeriod` keeps the last period or removes it. `apply(to:)` lowercases first, then drops a final period only when that period is the last non-whitespace character and is not part of an ellipsis, so questions and exclamations survive.

`DictationAppFormattingRule.apply` matches one rule by bundle id and returns the text untouched when no rule matches. `activeRules` keeps only rules with a bundle id and a formatting other than unchanged. `captureDictationFormatting` snapshots those rules when a dictation starts and asks `shouldBufferStreaming` whether the session must wait for the stop. In paste mode an app with a rule waits, so the words are formatted for the app that receives them. The paste path applies the rule through `prepareTextForTarget`.

`DictationFormattingTemplate.builtIns` supplies the starting points "Original", "Casual" and "Lowercase chat". A rule can also carry a saved template id. The rules change capitalization and punctuation only. The code leaves the wording and the cleanup prompt alone.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictation-app-formatting.swift` | Shared | line 9: DictationAppFormatting defines the two styles and rewrites a text |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 14019: captureDictationFormatting freezes the active rules and the streaming mode at dictation start |
| `native/muesli-native/sources/muesli-native-app/muesli-controller+dictation-formatting.swift` | Handler | line 9: updateDictationFormatting stores a change and drops a rule that returns to unchanged |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-app-formatting-tests.swift` | Automated test | Checks the lowercasing cases, the kept punctuation, the exact bundle match and the buffering decision |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/app-formatting.md`
- Origin: upstream

Related references:
- [app-formatting-settings.md](app-formatting-settings.md) - Edits a rule and saves a template
- [filler-words.md](filler-words.md) - Removes the spoken fillers before the formatting runs
