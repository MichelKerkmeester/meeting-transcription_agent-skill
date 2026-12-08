---
title: "Model downloads"
description: "The model download coordinator transfers the files of a model manifest, reports phase, byte and rate progress and validates each file."
trigger_phrases:
  - "model downloads"
  - "download progress"
  - "pause a model download"
  - "resume a model download"
  - "model download failed"
version: 1.0.0.0
---

# Model downloads

## 1. OVERVIEW

The model download coordinator transfers the files of a model manifest, reports phase, byte and rate progress and validates each file.

A person meets it in the "Models" screen, where a model card shows the progress bar, the current file and the remaining time. Speech backends that download their files through the coordinator also reach it when they prepare a model for dictation or a meeting. Apple Speech installs its assets through the system instead.

---

## 2. HOW IT WORKS

The `download` method on `ModelDownloadCoordinator` takes a `ModelDownloadManifest` and a destination directory. Requests that name the same model, the same destination and the same manifest contents share one job, and each caller still receives its own progress callback. A caller can pass `cancelWhenUnobserved` so the transfer stops when its last waiting caller cancels. `cancel` and `cancelAndWait` stop transfers by model, and `removeDownload` deletes the finished files, the partial files and the saved state.

`ModelDownloadManifest` holds the files for one model revision. Each `ModelDownloadFile` carries a relative path, a remote URL, an optional expected size and an optional SHA-256 digest. A path that would leave the destination directory is rejected. The coordinator checks free disk space before the transfer starts when every file states its size, writes each file to a partial file, and moves the partial file into place with `moveAtomically` when it is complete. A transient failure is retried with a growing pause. `ModelDownloadError` reports a stalled transfer, a size or checksum mismatch, a changed ETag and a conflicting in-flight download as readable text.

Progress arrives as `ModelDownloadProgress` snapshots. `ModelDownloadPhase` runs through `downloading`, `preparing`, `ready`, `paused` and `failed`. A snapshot carries the current file, `completedBytes`, `totalBytes`, `bytesPerSecond`, `estimatedSecondsRemaining` and `retryCount`. `fractionCompleted` returns a value between zero and one, or nil when no total is known. In the "Models" screen the card shows a progress bar, a phase label such as "Downloading" or "Preparing", the current file name and the byte and time detail, and a "Pause" button stops the transfer.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/model-download-coordinator.swift` | Shared | line 272: ModelDownloadCoordinator runs one shared job per model and destination, resumes partial files and reports progress |
| `native/muesli-native/sources/muesli-core/managed-asr-model-downloads.swift` | Shared | ManagedASRModelDownloader resolves the manifest and passes the destination and the progress handlers to the coordinator |
| `native/muesli-native/sources/muesli-core/hugging-face-model-manifest-resolver.swift` | Shared | HuggingFaceModelManifestResolver turns a repository tree into a size-aware manifest |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | The model card shows the progress bar, the phase label and the "Pause" button |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/model-download-coordinator-tests.swift` | Automated test | Suite "ModelDownloadCoordinator" checks manifest totals, path confinement, readable errors, resume and cancel behavior |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/model-downloads.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - The screen that starts and shows a download
- [parakeet-backend.md](parakeet-backend.md) - A backend that prepares its files through this coordinator
