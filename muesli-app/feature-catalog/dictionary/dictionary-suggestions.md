---
title: "Word suggestions from corrections"
description: "After a dictation the app reads focused app text and offers to add a noticed correction to the dictionary."
trigger_phrases:
  - "word suggestions from corrections"
  - "dictionary suggestions"
  - "suggested corrections"
  - "add correction"
version: 1.0.0.0
---

# Word suggestions from corrections

## 1. OVERVIEW

After a dictation the app reads focused app text and offers to add a noticed correction to the dictionary.

You meet the feature in the "Suggestions" section of the "Dictionary" screen, which holds the switch "Dictionary suggestions" and, when suggestions exist, a "Suggested Corrections" list. The app also shows a small card after a dictation when it sees you fix a word.

---

## 2. HOW IT WORKS

You turn on "Dictionary suggestions" on the "Dictionary" screen. When macOS has not granted Accessibility access, the app shows the alert "Enable Accessibility?" with "Enable" and "Cancel". The switch stays off until the permission is granted. A pending request is settled at the next launch of muesli when the permission has been granted by then and the request is at most 24 hours old.

### The prompt

With the switch on, `DictationCorrectionMonitor` reads the focused text after a dictation until `monitoringWindowSeconds` passes. It compares stable snapshots with the original transcript and passes them to `DictionaryCorrectionDetector`. A correction counts when the observed form loses an occurrence and the replacement gains one. One session stops after `maxSuggestionsPerSession` suggestions.

A suggestion appears as a floating card titled "Add correction?" with the observed text, the replacement, an "Add" button and an "Ignore" button. The card starts a countdown of `dismissDuration` and fades out when the countdown ends. Pointing at the card pauses the countdown and leaving the card resumes it. Only "Add" or "Ignore" suppresses the pair later, so a countdown that ends does not.

### The list

The "Suggested Corrections" section lists the stored `dictionarySuggestions` with the observed text, the replacement, how often it was seen and the app name. Each row has the buttons "Add" and "Dismiss", which VoiceOver reads as "Add correction" and "Dismiss correction". The list pages through the suggestions when more exist.

`addDictionarySuggestion` stores a new pair at the front of the list or increments the count of an existing pair. `acceptDictionarySuggestion` appends the pair as a dictionary entry unless the dictionary already holds it. In this fork the new entry carries an added date. A dismissed pair goes to `dismissedDictionarySuggestionKeys` and is not offered again while it is among the newest `maxDismissedDictionarySuggestionKeys` keys. The stored list is cut to `maxDictionarySuggestions` entries.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-suggestion-prompt-controller.swift` | Handler | line 10: DictionarySuggestionPromptController shows the floating card and runs its countdown |
| `native/muesli-native/sources/muesli-native-app/dictation-correction-monitor.swift` | Handler | line 975: DictationCorrectionMonitor polls focused text and emits suggestions |
| `native/muesli-native/sources/muesli-native-app/dictation-correction-monitor.swift` | Handler | line 30: DictionaryCorrectionDetector selects the correction pairs |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 167: handleDictionaryCorrectionPromptsToggle routes the switch through the controller |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 5243: addDictionarySuggestion stores a suggestion and queues the prompt |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 1846: DictionarySuggestion carries the observed and replacement text |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-suggestion-prompt-controller-tests.swift` | Automated test | Checks the auto-dismiss decisions at timer fire and after the fade |
| `native/muesli-native/tests/muesli-tests/dictionary-correction-detector-tests.swift` | Automated test | Checks which edit shapes become suggestions |
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks that an accepted suggestion gets an added date |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-suggestions.md`
- Origin: fork-changed (dictionary-sort-filter-tags)

Related references:
- [dictionary-screen.md](dictionary-screen.md) - The Dictionary screen
- [word-matching.md](word-matching.md) - Custom word matching
