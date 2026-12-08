---
title: "Sample history"
description: "The history sample command returns bounded samples of screen history and the selected saved sources for a fixed interval."
trigger_phrases:
  - "sample history"
  - "muesli-cli history sample"
  - "sample screen history"
  - "read history for a time range"
version: 1.0.0.0
---

# Sample history (muesli-cli history sample)

## 1. OVERVIEW

The history sample command returns bounded samples of screen history and the selected saved sources for a fixed interval.

A caller uses it to gather evidence for a question about past work without asking a model to answer that question.

---

## 2. HOW IT WORKS

`muesli-cli history sample` takes `from` and `until` timestamps, an inclusive start and an exclusive end. Both must carry a timezone, and `HistorySample.date` rejects a value without one. The interval may span at most 31 days, and `query` accepts at most 300 UTF-8 bytes.

`sources` takes a comma-separated list from `meetings`, `dictations`, `commands`, `quill`, `cotypist`, `chat` and `vidshots`. Leaving it empty returns screen history alone. An unknown source name fails with an input error.

Screen history is read from the `visual-memory` folder under the support directory, and only when `catalog.sqlite` exists inside it. An absent catalog counts as empty history. The command reads only the local database and the screen catalog, each when a chosen source needs it, and makes no model call.

The payload holds `from`, `until`, `captures`, `meetings`, `history` and `coverage`. `coverage` states that the result is partial and not exhaustive history. `MuesliHistoryAccess` rechecks every returned source in `sample` before it answers, and a changed source raises `GlobalSearchError.changedSources`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/history-command.swift` | Handler | line 21: HistorySample declares the interval options and the source list and prints the history packet |
| `native/muesli-native/sources/muesli-core/muesli-history-access.swift` | Shared | Buckets the interval, retrieves meetings and revalidates every source |
| `native/muesli-native/sources/muesli-core/muesli-history-reader.swift` | Shared | Reads each optional source class over the interval |
| `native/muesli-native/sources/muesli-core/muesli-history-kind.swift` | Shared | Declares the accepted source names |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-history-skill-tests.swift` | Automated test | Checks that a timestamp without a zone fails and that a zoned value equals the matching UTC value |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/history-sample.md`
- Origin: upstream

Related references:
- [history-read.md](history-read.md) - Reads one current text record
- [time-turner-history.md](time-turner-history.md) - Pages through screen history
