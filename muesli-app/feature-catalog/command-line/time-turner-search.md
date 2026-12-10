---
title: "Search screen history"
description: "The time-turner search command finds screen history captures by OCR text and returns them newest first as JSON."
trigger_phrases:
  - "search screen history"
  - "muesli-cli time-turner search"
  - "search screen ocr"
  - "find a screen capture by text"
version: 1.0.0.0
---

# Search screen history (muesli-cli time-turner search)

## 1. OVERVIEW

The time-turner search command finds screen history captures by OCR text and returns them newest first as JSON.

An agent uses it to locate a moment from earlier screen activity without invoking a model. The command reads the `catalog.sqlite` file inside the `visual-memory` folder of the support directory.

---

## 2. HOW IT WORKS

The caller can pass `--query` with a word or phrase, `--from` and `--until` bounds, `--app` for an exact bundle ID or app name, `--limit` and `--cursor`. Omitting `--query` browses captures in the range. `--limit` defaults to 50, and the check in `TimeTurnerSearch` accepts 1 to 1000.

`--from` is inclusive and `--until` is exclusive. When either bound is present it must be an ISO 8601 value with a timezone, and the command rejects a value without one. The command also rejects a range where the start is not earlier than the end. A missing catalog fails with "No Time Turner catalog at ..." and the fix names `--support-dir`.

`searchMoments` in `VisualMemoryStore` matches the phrase against the stored OCR and source text. The command reads one extra row to set `hasMore` and builds a `nextCursor` from the last returned row. Each `CapturePayload` carries `ocrText`, `appName`, `windowTitle`, `pixelWidth`, `pixelHeight`, `mediaPath`, `archiveFrameIndex` and `mediaExists`, while `screenshotPath` stays empty.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/time-turner-command.swift` | Handler | line 92: TimeTurnerSearch declares the search subcommand and its options and prints capture payloads |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 564: searchMoments queries captures by text, time range, app and cursor |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 394: MuesliCLI declares the root command and registers `TimeTurnerCommand` in its subcommand list |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/visual-memory-store-tests.swift` | Automated test | Exercises `searchMoments` text, app and time range filters on a read only store |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/time-turner-search.md`
- Origin: upstream

Related references:
- [time-turner-get.md](time-turner-get.md) - Reads one capture and exports its image
- [time-turner-history.md](time-turner-history.md) - Reads observations in time order
