---
title: "Cleanup model source"
description: "The app reads the newest on-device cleanup model builds from a signed catalog and keeps the bundled builds when that catalog cannot be verified."
trigger_phrases:
  - "cleanup model source"
  - "cleanup model catalog"
  - "cleanup model update"
  - "where do cleanup models come from"
version: 1.0.0.0
---

# Cleanup model source

## 1. OVERVIEW

The app reads the newest on-device cleanup model builds from a signed catalog and keeps the bundled builds when that catalog cannot be verified.

A user meets the result in the "Cleanup" category of the "Models" screen, where an installed model with a newer build shows an update card.

---

## 2. HOW IT WORKS

`CleanupModelCatalog.fetchLatest` downloads `cleanup-models.json` and its detached signature file from `defaultURL`. The `MUESLI_CLEANUP_MODEL_CATALOG_URL` environment variable overrides that URL. It checks the signature with `Curve25519.Signing.PublicKey`, using the `SUPublicEDKey` value of the bundle or `productionPublicKey`. A non-production build also accepts an unsigned catalog when `MUESLI_CLEANUP_MODEL_CATALOG_ALLOW_UNSIGNED` is set to 1.

`latestReleases` merges the accepted releases over `bundledLatest`, which holds the build each slot ships with. A release is kept only when `validationFailure` passes. That check requires a matching slot and runtime, a positive sequence and a version, a repository under `Muesli-HQ/`, a full hex revision, flat and unique file names whose first file is the one the runtime loads, a size and a lower-case SHA-256 digest for each file and, when a `minimumAppVersion` is given, one the app meets. A wrong signature raises `CatalogError.badSignature` and a schema other than 1 raises `CatalogError.unsupportedSchema`.

`fetchLatest` returns nil on any failure, so the previous set stays in place. `checkCleanupModelUpdates` calls it at most once per `6 * 3600` seconds after a fetch that worked, unless `force` is set, and never downloads weights. `ModelLibraryState` starts `latestCleanupReleases` from `bundledLatest`. `cleanupModelUpdates` lists the installed models whose catalog release has a higher `sequence`. The update prompt names the download size and states that cleanup keeps using the current model until the update finishes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cleanup-model-catalog.swift` | Shared | line 14: CleanupModelCatalog fetches and verifies the signed release list |
| `native/muesli-native/sources/muesli-native-app/cleanup-model-release.swift` | Shared | line 75: validationFailure rejects a release that the app could not run |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 815: checkCleanupModelUpdates refreshes the catalog on the controller's schedule |
| `native/muesli-native/sources/muesli-native-app/model-library-state.swift` | Shared | line 20: cleanupModelUpdates compares catalog releases with the installed ones |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | line 310: postProcessorUpdateMessage describes the download and the running model it keeps |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cleanup-model-update-tests.swift` | Automated test | Checks signature verification, the rejected release fields and the fallback to the bundled set |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/cleanup-source.md`
- Origin: upstream

Related references:
- [on-device-cleanup-model.md](on-device-cleanup-model.md) - Holds the pinned files that a release installs
- [cleanup-prompts.md](cleanup-prompts.md) - Edits the instructions that run on the model
