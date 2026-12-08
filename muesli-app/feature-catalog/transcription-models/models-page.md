---
title: "Models page"
description: "The Models screen lists the speech, meeting, cleanup, Quill and Cotypist models by category and gives every model card a download, a selection or a delete action."
trigger_phrases:
  - "models page"
  - "models screen"
  - "download a speech model"
  - "set active model"
  - "delete a model"
version: 1.0.0.0
---

# Models page

## 1. OVERVIEW

The Models screen lists the speech, meeting, cleanup, Quill and Cotypist models by category and gives every model card a download, a selection or a delete action.

A person opens it from the "Models" item in the sidebar to install a model, to compare installed models, or to change the model that dictation and meetings use.

---

## 2. HOW IT WORKS

The screen opens with the heading "Models" and a segmented control that switches between the categories `ModelsCategory` defines: "Dictation", "Live Meetings", "Cleanup", "Quill" and "Cotypist". The "Cotypist" category appears only when the build includes Cotypist. A card names the model, shows a size label and a description, and carries a status badge such as "Active" or "Downloaded". The card view also holds an "Incompatible" badge with greyed text and disabled buttons, but every card is built from an option the running macOS supports, so a downloaded model it does not support shows only as a row under "Unavailable downloads".

When the files are missing the card offers "Download". While files arrive the card offers "Pause" and shows a progress bar. When the files are installed the card offers "Set Active" if the model is not the active one and, unless the system manages that model, a delete button titled with the model name. Deleting asks for confirmation with the text "The downloaded model files will be removed from this Mac. You can download the model again later."

The "Parakeet Family" and "Whisper" cards use a "Variant" menu in place of separate cards, and each can add a "Language" menu: the Parakeet card for every variant on the `fluidaudio` backend, the Whisper card for a variant that is not English only. The "Unavailable downloads" disclosure lists installed models that the running macOS does not support and offers "Delete" for each. Every speech model card is built from `BackendOption.compatibleOptions` or behind an `isCompatible` check, so a model this Mac cannot run is not offered for selection. The Cotypist cards come from `CotypistModel.allCases`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | line 29: ModelsView declares the Models screen, its category content and its model cards |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 60: ModelsCategory declares the category titles and their order |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | BackendOption holds the label, the size label, the description, the installed check and the compatibility check for each model |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Shows ModelsView for the models tab |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Suite "BackendOption" checks that BackendOption.compatibleOptions keeps only the options the running macOS supports |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/models-page.md`
- Origin: upstream

Related references:
- [model-downloads.md](model-downloads.md) - Transfers the files a card installs
- [med-asr-terms.md](med-asr-terms.md) - Asks for terms before the MedASR download starts
