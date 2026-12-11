---
title: "MedASR license terms"
description: "MedASR requires an explicit acceptance of Google's terms, which the app collects in a scrollable alert and records in a versioned local file."
trigger_phrases:
  - "medasr license terms"
  - "medasr terms"
  - "review terms"
  - "accept medasr terms"
version: 1.0.0.0
---

# MedASR license terms

## 1. OVERVIEW

MedASR requires an explicit acceptance of Google's terms, which the app collects in a scrollable alert and records in a versioned local file.

A person meets the alert when they download MedASR from the "Models" screen or when they select it while the record is missing.

---

## 2. HOW IT WORKS

`MedASRTermsPresentation.request` reads the `isAccepted` record from `MedASRLicense` off the main actor. When the record is already accepted it calls `onAccepted()` at once. Otherwise it loads `MedASRLicense.agreementText()` and builds an alert titled "MedASR terms" with the text "Review Google's terms before using MedASR.", the buttons "Agree & Continue" and "Cancel", and a scroll view that holds the agreement. The call returns before the person answers, so the caller is not blocked.

Only the first button records acceptance. It runs `license.accept()`, which writes the version and the acceptance time to the record file, and then calls `onAccepted()`, which resumes the action the person started. Any other answer records nothing and resumes nothing. A read or write failure opens a second alert built from the error.

`MedASRTermsState` holds the snapshot the views read. `refresh` reads the record on a detached task and ignores a result that a newer refresh or an explicit `didAccept()` has replaced. In `ModelsView` the MedASR card shows a "Review terms" button while the model is active and the record is missing, and `startDownload` asks for acceptance before it begins a MedASR download.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/med-asr-terms-presentation.swift` | Handler | line 32: MedASRTermsPresentation builds the terms alert, records the answer and lays out the scroll view |
| `native/muesli-native/sources/muesli-core/med-asr-license.swift` | Shared | line 8: MedASRLicense reads and writes the versioned acceptance record and returns the agreement text |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 3602: requestMedASRLicense presents the alert and refreshes MedASRTermsState after acceptance |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Shows the "Review terms" button and asks for acceptance before a MedASR download |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/med-asr-tests.swift` | Automated test | Suite "MedASR" checks the scroll view, the non-blocking answer and the acceptance snapshot |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/med-asr-terms.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - The screen that offers the MedASR card
- [model-downloads.md](model-downloads.md) - The transfer that waits for acceptance
