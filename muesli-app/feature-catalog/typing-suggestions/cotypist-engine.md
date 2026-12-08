---
title: "Suggestion model"
description: "Cotypist runs a local base model on this Mac to continue the text before the caret, with a prompt cache that survives between keystrokes."
trigger_phrases:
  - "suggestion model"
  - "cotypist model"
  - "cotypist engine"
  - "local typeahead model"
version: 1.0.0.0
---

# Suggestion model

## 1. OVERVIEW

Cotypist runs a local base model on this Mac to continue the text before the caret, with a prompt cache that survives between keystrokes.

The model runs inside Muesli rather than in the input method, so the helper that handles keys holds no weights. The user meets the choice under "Model" in the "Cotypist" section of Settings.

---

## 2. HOW IT WORKS

### Core behavior

`CotypistEngine` is an actor. It loads one `ModelContainer` with `LLMModelFactory` and `CleanupHFTokenizerLoader` and holds it for the life of the engine. `complete` feeds the prompt, picks the most likely token at each step and returns a `CotypistCompletion` with the tokens, the stop reason, the reused token count and the time the prompt and the decode took.

Between requests the engine keeps a `CotypistState` cache. It reuses the longest shared prefix of the new prompt, trims the cache when the prompt shrinks and processes only the tokens that are new, plus the last prompt token, which it always feeds again. When the cache is empty or a layer cannot be trimmed, it starts a new cache and processes the whole prompt. `isCurrent` is checked before and during inference, so a request that newer typing has overtaken stops with `CancellationError` instead of holding the model.

When the user paused inside a word the request carries the half-typed word as `heal`. The engine then restricts the first tokens to the entries of `CotypistVocabulary` that `allowed` accepts, so the model finishes the typed word instead of starting a new one. A suggestion never begins with a line break. Generation stops at the first line break. `releaseCachedMemory` gives the cached buffers back to the system once the engine is gone.

### Models

`CotypistModel` lists the choices. Each case carries a `label`, a `repoID`, a pinned `revision`, a download directory and a `release` file list. `isDownloaded` checks the files on disk. `firstWordGate` maps `CotypistFrequency` to the minimum log-probability of the first suggested word. For the balanced and the more frequent setting a request made inside a word gets its own value.

`loadEngine` keeps one engine per selected model and warms it with a short request before the first suggestion. Changing the model in Settings loads the new one and frees the old one.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cotypist-engine.swift` | Shared | line 236: CotypistEngine loads the model and generates the continuation |
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Handler | Keeps one engine per model, warms it and drops it when another model is selected |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Holds `cotypistModel` and `cotypistFrequency` in `AppConfig` |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the model in use with a "Change" button |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cotypist-shaper-tests.swift` | Automated test | Checks that every model has a pinned, hashed download and that the frequency setting moves the first-word gate |
| `native/muesli-native/tests/muesli-tests/cotypist-model-comparison-tests.swift` | Automated test | When `MUESLI_COTYPIST_COMPARISON_REPORT` is set, runs the models over a synthetic corpus, or over the dictations of `MUESLI_COTYPIST_COMPARISON_DB` |

---

## 4. SOURCE METADATA

- Group: Typing suggestions
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `typing-suggestions/cotypist-engine.md`
- Origin: upstream

Related references:
- [cotypist-suggestions.md](cotypist-suggestions.md) - Where the suggestion appears and how it is accepted
- [cotypist-shaping.md](cotypist-shaping.md) - How the length and frequency settings change the output
