---
title: "Suggestion length and frequency"
description: "The suggestion length and frequency settings set how many words Cotypist shows and how sure the model must be before it shows anything."
trigger_phrases:
  - "suggestion length and frequency"
  - "cotypist suggestion length"
  - "cotypist suggestion frequency"
  - "how often to suggest"
version: 1.0.0.0
---

# Suggestion length and frequency

## 1. OVERVIEW

The suggestion length and frequency settings set how many words Cotypist shows and how sure the model must be before it shows anything.

The user meets both rows in the "Cotypist" section of Settings while Cotypist is on. `CotypistService` reads the config on every request, so a change applies to the next suggestion.

---

## 2. HOW IT WORKS

### The two settings

"Suggestion length" offers "One word", "Short phrase" and "Up to a sentence", which set `maxWords` on `CotypistSuggestionLength` to 1, 3 and 6. "How often to suggest" offers "Fewer, more accurate", "Balanced" and "More often" on `CotypistFrequency`, with the note "Fewer shows only suggestions the model is sure of."

### What the shaper keeps

For each request `CotypistService` builds `Thresholds` for `CotypistShaper` from `firstWordGate` and from `maxWords`, then `shape` returns the text to show or a `Rejection`. A first word below the gate fails with `lowConfidence`. After a typed space a continuation that would extend the previous word fails with `continuesPreviousWord`. A suggestion that starts a new word loses its leading space.

Later words are kept while their average token log-probability clears `trim`. The text stops after a word that ends a sentence. The last word is kept only when the model stopped by itself, so Tab never inserts half a word. A request made inside a word uses the mid-word gate. The "Finish half-typed words" setting allows that request and "Pause before completing" sets how long the helper waits before it asks.

The helper asks in two stages: the first word alone with `maxTokens` 4, then the whole suggestion with `maxTokens` 10. With a one-word setting a first reply that holds a word is complete, so the second request is skipped. A first word that ran past the first budget sets `retryFull`, and the second request still runs.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cotypist-shaper.swift` | Shared | line 14: CotypistShaper applies the first-word gate, the word limit and the trim rule |
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Handler | Builds the thresholds per request and sets the token budget |
| `native/muesli-native/sources/muesli-native-app/cotypist-engine.swift` | Shared | line 130: firstWordGate maps the frequency setting to a minimum first-word log-probability |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2255: CotypistSuggestionLength sets `maxWords` for each choice |
| `native/cotypist-input-method/CotypistController.m` | Handler | Sends the first-word request and then the full one |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Draws the "Suggestion length" and "How often to suggest" rows |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares `cotypist_length` and `cotypist_frequency` in the shared catalog |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cotypist-shaper-tests.swift` | Automated test | Covers the word limit and the gate from the two settings, the space rule and the complete-word rule |

---

## 4. SOURCE METADATA

- Group: Typing suggestions
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `typing-suggestions/cotypist-shaping.md`
- Origin: upstream

Related references:
- [cotypist-engine.md](cotypist-engine.md) - The model whose confidence the gate reads
- [cotypist-suggestions.md](cotypist-suggestions.md) - How the shaped suggestion is accepted
