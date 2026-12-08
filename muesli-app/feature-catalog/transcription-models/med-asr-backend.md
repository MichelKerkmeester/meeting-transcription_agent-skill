---
title: "MedASR backend"
description: "The MedASR backend transcribes English medical dictation locally after the user accepts the model terms."
trigger_phrases:
  - "medasr backend"
  - "medasr model"
  - "medasr terms"
  - "medical dictation model"
version: 1.0.0.0
---

# MedASR backend

## 1. OVERVIEW

The MedASR backend transcribes English medical dictation locally after the user accepts the model terms.

Users meet it as the "MedASR" card on the "Models" screen, which marks the model as English and links to the model terms.

---

## 2. HOW IT WORKS

A download or a model selection checks whether `MedASRLicense` reports `isAccepted`. If the terms are not accepted, `MedASRTermsPresentation` opens the "MedASR terms" alert with the agreement text and the "Agree & Continue" and "Cancel" buttons. Acceptance writes a versioned record and resumes the action.

`MedASRTranscriber` calls `requireAcceptance()` in `prepare` before it loads anything. The runtime reads the config and vocabulary, compiles `MedASR.mlpackage` and loads it for the CPU and Neural Engine. `prepare` then runs one prediction on a silent window as a warmup. `transcribe` reads the recording in `DiarizationPCMWindowReader` windows, decodes the CTC token ids and formats the text with `MedASRFormatting.render`.

The model is offered for dictation. Meeting model selection rejects MedASR because it is optimized for dictation. The terms record is separate from the model files, so deleting the model does not clear the acceptance.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/med-asr-backend.swift` | Shared | line 111: MedASRTranscriber requires the accepted terms, prepares the runtime and decodes windowed audio |
| `native/muesli-native/sources/muesli-core/med-asr-license.swift` | Shared | Stores and checks the versioned terms acceptance record |
| `native/muesli-native/sources/muesli-native-app/med-asr-terms-presentation.swift` | Handler | Shows the "MedASR terms" alert and records acceptance |
| `native/muesli-native/sources/muesli-core/med-asr-model.swift` | Shared | Defines the model ID, window sizes and required files |
| `native/muesli-native/sources/muesli-native-app/med-asr-frontend.swift` | Shared | Defines `MedASRAudioWindows` and `MedASRFormatting` |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "MedASR" card with the "Review terms" action |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `requestMedASRLicense` runs the terms alert before selection |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Requires the terms before preparing MedASR and routes dictation |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines `BackendOption.medASR` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/med-asr-tests.swift` | Automated test | Checks `MedASRTranscriber` preparation, `MedASRLicense` acceptance and the model plan |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/med-asr-backend.md`
- Origin: upstream

Related references:
- [med-asr-terms.md](med-asr-terms.md) - Covers the MedASR license terms and acceptance
- [models-page.md](models-page.md) - Describes the model cards and activation controls
