---
title: "On-device cleanup model"
description: "An on-device cleanup model is a pinned set of files from a Hugging Face repository that the app checks by size and SHA-256 before it loads the weights."
trigger_phrases:
  - "on-device cleanup model"
  - "local cleanup model"
  - "download a cleanup model"
  - "cleanup model files"
version: 1.0.0.0
---

# On-device cleanup model

## 1. OVERVIEW

An on-device cleanup model is a pinned set of files from a Hugging Face repository that the app checks by size and SHA-256 before it loads the weights.

A user meets it as the "Cleanup model" row under an on-device "Cleanup source" in the "Dictation Cleanup" section of the "Dictations" settings pane and as a card in the "Cleanup" category of the "Models" screen.

---

## 2. HOW IT WORKS

`ManagedCleanupModel` stores the repository id, a fixed revision and the file list. Each entry becomes a `ModelDownloadFile` whose remote URL points at a file on huggingface.co built from the repository id, the revision and the file name, with an expected byte count and a SHA-256 digest. The initializer requires a non-empty artifact list and takes the first artifact as the model file, exposed as `modelFilename`. `sizeLabel` and `downloadSizeLabel` produce the size strings the interface shows.

`manifest` builds the download request for the listed files. `isPresent` accepts a folder only when every listed path is a regular file of the expected size. `validate(modelURL:)` repeats that type and size check and then hashes each file, so a wrong size, a wrong file type or a different digest stops the load.

The app carries the descriptors `gemma`, `lfm`, `qwen08` and `qwen`. The local post-processor calls `validate(modelURL:)` on the matching descriptor before it builds the `LLM`. `artifact` turns a release from the catalog into the same descriptor shape, so an installed release and the pinned constant are checked alike.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/managed-cleanup-model.swift` | Shared | line 9: ManagedCleanupModel pins the repository files and validates a local copy |
| `native/muesli-native/sources/muesli-native-app/qwen3-post-processor.swift` | Shared | line 472: loadBot validates the descriptor before it creates the LLM |
| `native/muesli-native/sources/muesli-native-app/cleanup-model-release.swift` | Shared | line 62: artifact maps a catalog release onto a ManagedCleanupModel |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Draws the "Cleanup model" row or the "View cleanup models" button when no model fits |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 124: cleanupModelDefinitions builds the choices for the `cleanup_on_device_model` setting |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cleanup-v2-tests.swift` | Automated test | Calls `ManagedCleanupModel.qwen08.validate` on a downloaded copy when `MUESLI_QWEN08_VERIFY_FILE` and `MUESLI_V12_GOLDEN_ROOT` are set |
| `native/muesli-native/tests/muesli-tests/llm-generation-limit-tests.swift` | Automated test | Calls `ManagedCleanupModel.lfm.validate` on a downloaded copy when `MUESLI_V12_GOLDEN_ROOT` is set |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/on-device-cleanup-model.md`
- Origin: upstream

Related references:
- [cleanup-source.md](cleanup-source.md) - Supplies the newer releases of these files
- [cleanup-thinking.md](cleanup-thinking.md) - Sets the thinking level the hosted cleanup models use
