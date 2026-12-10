---
title: "Get a screen capture"
description: "The time-turner get command reads one screen capture and can export its still or archived frame as a new PNG file."
trigger_phrases:
  - "get a screen capture"
  - "muesli-cli time-turner get"
  - "export a capture png"
  - "read capture ocr"
version: 1.0.0.0
---

# Get a screen capture (muesli-cli time-turner get)

## 1. OVERVIEW

The time-turner get command reads one screen capture and can export its still or archived frame as a new PNG file.

An agent uses it after a search to read the OCR of one capture or to obtain the image for visual inspection.

---

## 2. HOW IT WORKS

The command takes a capture ID from `time-turner search`. Without `--output` it returns the capture's `ocrText`, app and window metadata, pixel size, media path and archive frame index in a `CapturePayload`. `screenshotPath` stays empty.

With `--output`, the command refuses an existing destination with "Output already exists: ...". It also refuses an expired capture and reports that OCR and app history remain available without `--output`. A capture with `archiveFrameIndex` is decoded from the archived video at that frame through `AVAssetImageGenerator`, and other captures are decoded from the still image. A check in `TimeTurnerGet` requires the image to be at least 100 pixels wide and 100 pixels tall. The PNG is written with the `withoutOverwriting` option and its path is returned in `screenshotPath`.

An unknown ID fails with "Capture not found: ...". The global `--support-dir` option selects the support folder that holds the catalog.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/time-turner-command.swift` | Handler | line 136: TimeTurnerGet declares the get subcommand, the output option and the image export |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 548: moment reads one capture record by ID |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 364: url resolves a relative media path and rejects paths outside the store root |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 375: MuesliCLI declares the root command and registers `TimeTurnerCommand` in its subcommand list |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/visual-memory-store-tests.swift` | Automated test | Exercises `moment` reads for present and missing IDs and media path resolution through `url` |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/time-turner-get.md`
- Origin: upstream

Related references:
- [time-turner-search.md](time-turner-search.md) - Finds captures by OCR text
- [captures-get.md](captures-get.md) - Reads a Vidshot summary and artifact paths
