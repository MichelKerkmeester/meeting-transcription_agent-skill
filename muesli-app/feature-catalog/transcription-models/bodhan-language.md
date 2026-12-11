---
title: "Bodhan language"
description: "The Bodhan language setting tells a Bodhan model which Indian language to expect, or lets the model detect it."
trigger_phrases:
  - "bodhan language"
  - "bodhan language menu"
  - "bodhan auto-detect"
  - "indic asr language"
version: 1.0.0.0
---

# Bodhan language

## 1. OVERVIEW

The Bodhan language setting tells a Bodhan model which Indian language to expect, or lets the model detect it.

The user meets it in the "Bodhan language" row while a Bodhan model is the selected speech model.

---

## 2. HOW IT WORKS

`BodhanLanguage` holds one case per language code plus `automatic`, labeled "Auto-detect". `defaultLanguage` is `hindi`. The choice is stored in `bodhanLanguage` under the config key `indic_asr_language`, and `resolvedBodhanLanguage` reads it back.

The row is registered as `bodhan_language` and lists every case of `BodhanLanguage`. `choices` limits what a model can decode: the core models drop `chhattisgarhi` and `haryanvi`, the flex models keep every case, and an unknown model returns nothing. `supported` returns `automatic` when the saved choice does not fit the model, so a Flex-only language falls back without losing the saved preference. `indicLanguageMenu` builds the menu from the choices for the selected model.

`transcribe` and `transcribePreview` pass the resolved code to the runtime. `automatic` becomes no language at all, and the recorded sample reports `wasAutoDetected` as true. The script is a separate setting. `BodhanOutputMode` offers `native`, `mixed` and `romanized`. Its `supported` keeps a core model on `native`. The "Bodhan output" row appears only for a flex model.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/bodhan-backend.swift` | Shared | line 76: BodhanLanguage declares the language cases, the per-model choices and the fallback |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2309: bodhanLanguage stores the chosen code in the config |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Registers the "Bodhan language" setting with an activation that checks model support |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1447: indicLanguageMenu shows the control with the choices for the selected model |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4044: selectBodhanLanguage writes the choice into the config |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/bodhan-backend-tests.swift` | Automated test | Checks the per-model choice lists, the Flex-only fallback and the default `hindi` |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/bodhan-language.md`
- Origin: upstream

Related references:
- [bodhan-backend.md](bodhan-backend.md) - The Bodhan speech backend this setting applies to
- [whisper-language.md](whisper-language.md) - The language setting for the Whisper models
