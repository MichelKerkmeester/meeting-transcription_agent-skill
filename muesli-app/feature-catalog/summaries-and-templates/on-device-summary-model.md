---
title: "On-device summary model"
description: "The on-device summary model writes meeting notes with a downloaded Gemma 4 model that runs on this Mac."
trigger_phrases:
  - "on-device summary model"
  - "gemma 4 on-device"
  - "local meeting summary"
  - "downloaded gemma model"
version: 1.0.0.0
---

# On-device summary model

## 1. OVERVIEW

The on-device summary model writes meeting notes with a downloaded Gemma 4 model that runs on this Mac.

A user selects "Gemma 4 (on-device)" as the "Summary backend" in Settings and picks a downloaded model in the "Model" row.

---

## 2. HOW IT WORKS

A user selects "Gemma 4 (on-device)" as the "Summary backend" and picks a downloaded model in the "Model" row. The row description says "Runs entirely on this Mac. Uses downloaded Gemma 4 models and supports meeting and document text."

The choice is stored in `gemmaChatModel`. The `gemmaMLX` backend reads it as its model setting through `modelKeyPath`. The model list comes from `Gemma4LiteRTModel.generalPurpose`. Each model uses its `nativeChatModelID`.

`MeetingTextGenerationClient` prepares `GemmaChatCapabilities` for the selected model. The native chat runtime calls `GemmaNativeAudioTranscriber` and runs `generateChat` with the template instructions and transcript. The backend counts as usable on macOS 15 or later when one of the general-purpose Gemma models is downloaded.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2379: gemmaChatModel stores the selected on-device Gemma model |
| `native/muesli-native/sources/muesli-native-app/gemma4-litert-backend.swift` | Shared | Defines `Gemma4LiteRTModel` and the general-purpose model list |
| `native/muesli-native/sources/muesli-native-app/gemma-meeting-chat.swift` | Shared | Defines `nativeChatModelID` and `GemmaChatCapabilities` |
| `native/muesli-native/sources/muesli-native-app/meeting-text-generation-client.swift` | Shared | Routes the local backend to the native Gemma chat runtime |
| `native/muesli-native/sources/muesli-native-app/gemma-native-audio-transcriber.swift` | Shared | Runs the prompt with `generateChat` on the local model |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Model" row and its description in "Meeting Summaries" |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/gemma-meeting-chat-tests.swift` | Automated test | Checks the selected model binding, capability detection and model round trip |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/on-device-summary-model.md`
- Origin: upstream

Related references:
- [summary-backend.md](summary-backend.md) - Meeting summary backend
- [meeting-summary.md](meeting-summary.md) - Meeting notes by a model
