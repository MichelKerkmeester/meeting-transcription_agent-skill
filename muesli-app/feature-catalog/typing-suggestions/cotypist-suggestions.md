---
title: "Inline typing suggestions"
description: "While you type in any app, Cotypist shows the next words after the caret as ghost text that a Tab press inserts."
trigger_phrases:
  - "inline typing suggestions"
  - "cotypist"
  - "ghost text"
  - "tab to accept a suggestion"
  - "typeahead suggestions"
version: 1.0.0.0
---

# Inline typing suggestions

## 1. OVERVIEW

While you type in any app, Cotypist shows the next words after the caret as ghost text that a Tab press inserts.

The user turns it on in the "Cotypist" section of Settings and meets the ghost text in the text field of the frontmost app. The text arrives through an input source that the user adds to macOS. The helper holds no permissions of its own.

---

## 2. HOW IT WORKS

The input method sees each key first. After a space or one of the marks `.,;:!?)` it waits `kBoundaryDelay` and asks Muesli for a suggestion over a Unix socket named `cotypist.sock` in the app's support directory. Inside a word it waits for the pause set under "Pause before completing" instead. The reply appears as marked text after the caret. A plain Tab inserts all of it. Option-Right inserts its next word. Any other key clears the ghost and lets the key through.

`CotypistService` reads the text before the caret from the field itself when the app hands it over. When the app hands over nothing it uses the accessibility capture. When that capture holds an agent prompt box, a line that starts with `❯` and a space between two rule lines of at least ten box drawing characters, it uses the text of the box and up to 40 lines above it. It refuses before any model work when the app is on the quiet list. The same happens when the caret sits at the start of the field or when the selected model is not downloaded. While "Privacy mode" is on it answers nothing.

`CotypistEngine` continues the prompt and `CotypistShaper` decides what is shown. When the helper reports the outcome of a shown suggestion, it becomes a `CotypistSuggestionEvent` with the outcome `accepted`, `partial`, `ignored` or `dismissed`. `recordCotypistSuggestion` writes it to the local database. An accepted suggestion refreshes the timeline. Turning the feature off with "Typeahead suggestions" releases the engine.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Handler | line 20: CotypistService answers each request, gates it and records the outcome |
| `native/cotypist-input-method/CotypistController.m` | Handler | line 183: handleEvent waits for the boundary, draws the ghost and applies the accept keys |
| `native/muesli-native/sources/muesli-native-app/cotypist-socket-server.swift` | Shared | line 13: CotypistSocketServer serves one JSON request per connection and checks the peer's signature |
| `native/muesli-native/sources/muesli-native-app/cotypist-engine.swift` | Shared | Loads the model and returns the continuation with per-token log-probabilities |
| `native/muesli-native/sources/muesli-native-app/cotypist-shaper.swift` | Shared | Turns a raw continuation into the text to show or a rejection |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2002: cotypistSettingsSection draws the switch, the key hints and the options |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Wires the config, the store and the screen capture gate into the service at launch |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | Stores suggestion outcomes and their timeline sessions |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | line 214: CotypistSuggestionEvent declares the recorded fields and the outcomes |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cotypist-history-tests.swift` | Automated test | Covers the outcome message, the sentence kept with an accepted suggestion and the settings refusal in a build without the helper |
| `native/muesli-native/tests/muesli-tests/cotypist-shaper-tests.swift` | Automated test | Covers the half-typed word split and the screen text that reaches the model |

---

## 4. SOURCE METADATA

- Group: Typing suggestions
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `typing-suggestions/cotypist-suggestions.md`
- Origin: upstream

Related references:
- [cotypist-engine.md](cotypist-engine.md) - The local model that proposes the continuation
- [cotypist-quiet-apps.md](cotypist-quiet-apps.md) - Applications where the ghost text stays away
