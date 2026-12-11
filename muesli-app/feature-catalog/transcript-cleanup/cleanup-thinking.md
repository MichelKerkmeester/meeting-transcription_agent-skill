---
title: "Cleanup thinking level"
description: "The user picks how much reasoning the hosted cleanup model spends before it returns the cleaned text."
trigger_phrases:
  - "cleanup thinking level"
  - "transcript cleanup thinking"
  - "cleanup reasoning effort"
  - "thinking level for cleanup"
version: 1.0.0.0
---

# Cleanup thinking level

## 1. OVERVIEW

The user picks how much reasoning the hosted cleanup model spends before it returns the cleaned text.

The choice is the "Thinking" row in the "Dictation Cleanup" section of the "Dictations" settings pane. The row appears only for a cleanup source whose selected model lists thinking levels.

---

## 2. HOW IT WORKS

The row renders the `cleanup_thinking` setting, which the settings definitions label "Transcript cleanup thinking" and draw as a discrete slider. Its options come from `selectableEfforts` on `ReasoningEffortPolicy`, so the slider offers only the levels that the current cleanup model accepts. The stored value is `transcriptCleanupReasoningEffort`, a `ReasoningEffort` that can also be empty.

`TranscriptCleanupClient` passes the stored level to `generate`, which hands it to the ChatGPT and OpenAI transports. `openAIRequestBody` adds a `reasoning` object with an `effort` value when the effort policy returns one for that model. A level outside the model list resolves to that model's default level. A model with no listed levels sends no `reasoning` field.

The setting covers the ChatGPT and OpenAI cleanup sources. The Anthropic cleanup path asks for `AnthropicModelPolicy.briefTaskEffort(for:)` instead and does not read the stored level.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2437: transcriptCleanupReasoningEffort stores the chosen level on the app config |
| `native/muesli-native/sources/muesli-native-app/transcript-cleanup-client.swift` | Shared | line 173: generate forwards the level to the hosted cleanup request |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `cleanup_thinking` setting over the levels the model accepts |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1454: hostedCleanupSettings draws the "Thinking" row for the ChatGPT and OpenAI sources |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the per-model defaults of `ReasoningEffortPolicy` and the config round trip of `transcriptCleanupReasoningEffort` |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/cleanup-thinking.md`
- Origin: upstream

Related references:
- [transcript-cleanup.md](transcript-cleanup.md) - Runs the request that carries the thinking level
- [cleanup-prompts.md](cleanup-prompts.md) - Sets the instructions the model reasons about
