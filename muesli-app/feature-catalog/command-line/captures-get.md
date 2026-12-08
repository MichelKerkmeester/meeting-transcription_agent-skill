---
title: "Get a Vidshot capture"
description: "The captures get command prints one Vidshot summary, the artifact paths that exist and the recorded failures."
trigger_phrases:
  - "get a vidshot capture"
  - "muesli-cli captures get"
  - "vidshot capture summary"
  - "read vidshot artifact paths"
version: 1.0.0.0
---

# Get a Vidshot capture (muesli-cli captures get)

## 1. OVERVIEW

The captures get command prints one Vidshot summary, the artifact paths that exist and the recorded failures.

A caller runs it after `muesli-cli captures list` to read the saved summary of one capture and to learn which files a later step may open.

---

## 2. HOW IT WORKS

`muesli-cli captures get` takes a capture ID, or the word `latest` for the newest capture. The `--manifest` flag adds the validated manifest under `manifest`. Without the flag that field is empty.

The `load` step in `CapturesReader` tests each artifact named in the manifest. It keeps a path only when the file exists and is readable, and it appends a warning for every artifact it drops. When `summary.md` is absent it rebuilds the text with `FeedbackCaptureContext.summary` and warns that the saved summary was missing. A capture whose state is `recording` or `processing` also gets a warning that its artifacts may be incomplete.

The payload holds `id`, `createdAtMs`, `durationMs`, `state`, `title`, `bundlePath`, `summary`, `paths` and `failures`. `paths` carries `manifest`, `summary`, `frames`, `contactSheet`, `video` and `audio`. An unknown id, or `latest` with no saved capture, raises a not-found error.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/captures-command.swift` | Handler | line 265: CapturesGetCommand declares the command, the manifest flag and the detail payload |
| `native/muesli-native/sources/muesli-core/feedback-capture-context.swift` | Shared | Rebuilds the summary text when the saved summary is missing |
| `native/muesli-native/sources/muesli-core/feedback-capture-store.swift` | Shared | Resolves bundle and artifact paths and reads the saved manifest |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/captures-cli-tests.swift` | Automated test | Runs the command on fixtures and checks the summary, the paths, the warnings and the manifest flag |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/captures-get.md`
- Origin: upstream

Related references:
- [captures-list.md](captures-list.md) - Lists the saved Vidshot captures
- [captures-frames.md](captures-frames.md) - Reads the saved screenshots of one capture
