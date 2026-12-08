---
title: "Bodhan speech backend"
description: "The Bodhan backend transcribes Indian-language speech with the Core and Flex models and an output script choice."
trigger_phrases:
  - "bodhan speech backend"
  - "bodhan core"
  - "bodhan flex"
  - "bodhan language"
  - "bodhan output script"
version: 1.0.0.0
---

# Bodhan speech backend

## 1. OVERVIEW

The Bodhan backend transcribes Indian-language speech with the Core and Flex models and an output script choice.

Users choose the "Bodhan Core" or "Bodhan Flex" card on the "Models" screen and set the language there or in Settings. Flex also carries an output script menu.

---

## 2. HOW IT WORKS

The "Bodhan Core" and "Bodhan Flex" cards each offer a "Precision" picker with the Pro and Lite variants and a "Language" menu. "Download" fetches the model files and "Set Active" makes the selected variant the dictation model.

`BodhanTranscriber` loads the selected model and warms it up with silent audio. It decodes a full recording in overlapping windows and `BodhanTranscriptMerger` joins the window texts. Core models force the `native` output mode. Flex models also accept `mixed` and `romanized`. If the selected model does not offer the saved language, `BodhanLanguage` uses `automatic`.

With "Watch text appear during hands-free mode" enabled, the hands-free preview calls `transcribePreview`. The preview reuses a prepared runtime or validated cached files and never starts a download. Settings shows "Bodhan language" and, for Flex, "Bodhan output". The model card limits the language menu to the values that `BodhanLanguage.choices` returns.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/bodhan-backend.swift` | Shared | line 248: BodhanTranscriber loads the selected model, decodes preview and full recordings and merges overlapping text |
| `native/muesli-native/sources/muesli-native-app/bodhan-model-store.swift` | Shared | Defines `BodhanModel` model IDs, tier names, cache folders and downloads |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "Bodhan Core" and "Bodhan Flex" cards with the "Precision", "Language" and "Output" controls |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Bodhan language" and "Bodhan output" rows |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `bodhan_language` and `bodhan_output` settings |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Routes dictation and meeting audio to the Bodhan transcriber and reports language samples |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines the `BackendOption` entries and the `resolvedBodhanLanguage` and `resolvedBodhanOutputMode` values |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/bodhan-lifecycle-tests.swift` | Automated test | Exercises `BodhanTranscriber` preview loading, language and output-mode selection and shutdown during preparation |
| `native/muesli-native/tests/muesli-tests/bodhan-backend-tests.swift` | Automated test | Checks `BodhanModel` tier names, `BodhanOutputMode` token limits and `BodhanPreviewMetadata` measurements |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/bodhan-backend.md`
- Origin: upstream

Related references:
- [bodhan-language.md](bodhan-language.md) - Explains the Bodhan language preference
- [models-page.md](models-page.md) - Describes the model cards and activation controls
