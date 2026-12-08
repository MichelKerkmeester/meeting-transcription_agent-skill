---
title: "Quill rewrites selected text"
description: "Quill turns a spoken instruction into one replacement for the highlighted text or one insertion at the cursor."
trigger_phrases:
  - "quill rewrites selected text"
  - "quill rewrite"
  - "quill writing model"
  - "rewrite selected text with voice"
version: 1.0.0.0
---

# Quill rewrites selected text

## 1. OVERVIEW

Quill turns a spoken instruction into one replacement for the highlighted text or one insertion at the cursor.

The user meets it in a writing request. The app sends the spoken instruction and the highlighted text to the configured writing model. One validated result comes back for the target.

---

## 2. HOW IT WORKS

### Core behavior

`QuilTransformationPrompt` builds the writing request. `userPrompt` sends one JSON payload with `mode` set to `rewrite_selection` or `generate_at_cursor`, the `spoken_instruction` and, when text is highlighted, the `highlighted_text`. App context is trimmed to `maxAppContextCharacters`, which defaults to `localAppContextCharacterLimit`.

`system` tells the model to apply exactly the requested change, to keep facts and names that the instruction does not touch and to return one paste-ready result without commentary. The `audioSystem` variant states that the attached audio holds the spoken instruction.

`QuilModelPolicy` checks the request before generation. `validate` bounds the selection by `localMaximumInputCharacters` or `remoteMaximumInputCharacters`. A local model must report `supportsQuil`. `QuilTransformationOutput` trims the answer, rejects empty output, rejects output above `maximumOutputCharacters` and rejects commentary or option lists. `transformSelectedTextForQuil` retries once with `correctiveUserPrompt` when the first answer is rejected for commentary.

### Settings

`WritingService` runs this path with `quilBackend` and `quilModel`. "Quill writing model source" (`quill_source`) sets the backend and "Local Quill writing model" (`quill_local_model`) sets a local model. "Quill rewrite selected text" (`enableQuilMode`) turns Quill on. The computer use `edit_text` action calls `prepare` to write the result into an observed text field. Quill's conversational turns use their own assistant prompt and tools.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/quil-transformation.swift` | Shared | line 45: QuilTransformationPrompt builds the rewrite payload and states the output contract |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | `transformSelectedTextForQuil` validates, generates and retries once |
| `native/muesli-native/sources/muesli-native-app/writing-service.swift` | Shared | `WritingService` runs the writing path with the Quill backend and model |
| `native/muesli-native/sources/muesli-native-app/computer-use-planner-runtime.swift` | Handler | Calls `prepare` for the `edit_text` action of a computer use run |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `quill_source` and `quill_local_model` controls and the `quill` toggle that sets `enableQuilMode` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/quil-transformation-tests.swift` | Automated test | Checks `QuilTransformationPrompt`, `QuilModelPolicy` and `QuilTransformationOutput` |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/quill-rewrite.md`
- Origin: upstream

Related references:
- [quill-assistant.md](quill-assistant.md) - Quill assistant window
- [quill-instruction-preview.md](quill-instruction-preview.md) - Quill instruction preview
