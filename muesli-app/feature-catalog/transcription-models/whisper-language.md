---
title: "Whisper language"
description: "The Whisper language setting pins the spoken language that a Whisper model decodes, or lets WhisperKit detect it."
trigger_phrases:
  - "whisper language"
  - "whisper decode language"
  - "auto-detect whisper language"
  - "whisper cantonese"
version: 1.0.0.0
---

# Whisper language

## 1. OVERVIEW

The Whisper language setting pins the spoken language that a Whisper model decodes, or lets WhisperKit detect it.

The user meets it in the "Whisper language" row, which appears only while a multilingual Whisper model is the selected speech model.

---

## 2. HOW IT WORKS

`WhisperKitLanguage` holds one case per language code plus `auto`, labeled "Auto-detect". `defaultLanguage` is `auto`. The choice is stored in `whisperLanguage` under the config key `whisper_language`, and `resolvedWhisperLanguage` reads it back. The "Whisper language" row is shown when `supportsWhisperLanguageSelection` is true, which needs the `whisper` backend and a model name that does not end in `.en`.

When a decode starts, `makeDecodeOptions` asks `preferenceForLoadedModel` for the effective language. `auto` produces options with `detectLanguage` set, so WhisperKit detects the language. An explicit case produces options with that ISO code. An English-only model returns no preference, so the default decode options stay in English and the saved choice has no effect.

`isSupported` decides which choices a model offers: an English-only model offers only `auto`, and `cantonese` is offered only for a model whose name contains "large-v3". Voice control refuses Cantonese on other models with "Cantonese requires Whisper Large Turbo. Change the Whisper model in Models first." The control is registered as `whisper_language`. `whisperLanguageMenu` passes the allowed choices for the loaded model.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2325: whisperLanguage stores the chosen code in the config |
| `native/muesli-native/sources/muesli-native-app/whisper-cpp-backend.swift` | Shared | line 251: makeDecodeOptions turns the choice into WhisperKit decode options |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Registers the "Whisper language" setting and its choices |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1433: whisperLanguageMenu limits the control to the languages the loaded model can decode |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks which models offer the setting and that the decode options carry the pinned code |
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks that the `whisper_language` setting lists every `WhisperKitLanguage` case |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/whisper-language.md`
- Origin: upstream

Related references:
- [whisper-backend.md](whisper-backend.md) - The Whisper speech backend this setting applies to
- [bodhan-language.md](bodhan-language.md) - The language setting for the Bodhan models
