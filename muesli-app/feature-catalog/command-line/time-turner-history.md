---
title: "Read screen history"
description: "The time-turner history command reads sampled screen observations and OCR oldest first for a fixed time range."
trigger_phrases:
  - "read screen history"
  - "muesli-cli time-turner history"
  - "screen observations oldest first"
  - "screen ocr timeline"
version: 1.0.0.0
---

# Read screen history (muesli-cli time-turner history)

## 1. OVERVIEW

The time-turner history command reads sampled screen observations and OCR oldest first for a fixed time range.

An agent uses it to reconstruct what apps and windows were on screen in order. The command reads only and exports no image.

---

## 2. HOW IT WORKS

The caller chooses a range with `--last` or with both `--from` and `--until`. `--last` accepts a positive duration with an `m`, `h` or `d` suffix, such as `6h`, and the check in `TimeTurnerHistory` caps it at 366 days. The command rejects a call that mixes `--last` with `--from` or `--until`.

`--limit` defaults to 100 and accepts 1 to 1000. `--app` matches an exact bundle ID or app name, case-insensitive. A `--cursor` retains the original range and app filter, and the command rejects a cursor that conflicts with a passed filter.

`searchMoments` with `chronological` set to true returns observations in ascending `capturedAtUnix` order. The payload repeats `from`, `until`, `app` and `order`, and adds the `coverage`, `evidencePolicy` and `retention` statements. Each observation is a `CapturePayload` with OCR text and metadata, and no screenshot is written.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/time-turner-command.swift` | Handler | line 206: TimeTurnerHistory declares the history subcommand, the range options and the history payload |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 564: searchMoments reads observations in ascending order when chronological is set |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 364: MuesliCLI declares the root command and registers `TimeTurnerCommand` in its subcommand list |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/visual-memory-store-tests.swift` | Automated test | Exercises the `searchMoments` time range and app filters that history reads use |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/time-turner-history.md`
- Origin: upstream

Related references:
- [time-turner-search.md](time-turner-search.md) - Finds captures by OCR text
- [history-sample.md](history-sample.md) - Samples cross source history
