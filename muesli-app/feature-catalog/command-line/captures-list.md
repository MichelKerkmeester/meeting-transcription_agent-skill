---
title: "List Vidshot captures"
description: "The captures list command lists recent Vidshot captures with their state, duration, title and bundle path."
trigger_phrases:
  - "list vidshot captures"
  - "muesli-cli captures list"
  - "recent vidshot captures"
  - "vidshot capture ids"
version: 1.0.0.0
---

# List Vidshot captures (muesli-cli captures list)

## 1. OVERVIEW

The captures list command lists recent Vidshot captures with their state, duration, title and bundle path.

A caller uses the returned `id` with `captures get`, `captures frames` or `captures zoom`. The command reads the `vidshots` table through `FeedbackCaptureStore`.

---

## 2. HOW IT WORKS

`muesli-cli captures list` takes `--limit`, which defaults to 10. `validate()` rejects a value of zero or less with "Vidshot --limit must be greater than zero."

When no database exists at the resolved path, the command returns an empty `data` array with the warning "No Muesli database exists at the resolved path." Otherwise `CapturesReader` ensures the database is available and opens `FeedbackCaptureStore`. `list` reads `vidshots` ordered by `created_at` and `id` descending, applies the limit and maps each row to a `CaptureListRow` with `id`, `createdAtMs`, `durationMs`, `state`, `title` and `bundlePath`.

The `state` value is a `FeedbackCaptureState`. Warnings travel in the response envelope. The `main` method of `MuesliCLI` routes `captures` arguments through `CapturesCommand`, so parser errors keep the same JSON failure envelope. The global `--db-path` and `--support-dir` options choose the database.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/captures-command.swift` | Handler | line 249: CapturesListCommand declares the list subcommand and the limit option. `CaptureListRow` is declared at line 48 |
| `native/muesli-native/sources/muesli-core/feedback-capture-store.swift` | Shared | line 226: list reads capture records from the `vidshots` table |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 382: main routes `captures` arguments through `CapturesCommand` error handling |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/captures-cli-tests.swift` | Automated test | Checks that `CapturesListCommand` parses with its default limit and that an absent database returns an empty list |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/captures-list.md`
- Origin: upstream

Related references:
- [captures-get.md](captures-get.md) - Reads a Vidshot summary and its paths
- [captures-frames.md](captures-frames.md) - Reads the saved screenshots of a capture
