---
title: "Read capture frames"
description: "The captures frames command lists the screenshots that a Vidshot capture saved, with their timestamps and absolute paths."
trigger_phrases:
  - "read capture frames"
  - "muesli-cli captures frames"
  - "vidshot screenshots"
  - "list capture keyframes"
version: 1.0.0.0
---

# Read capture frames (muesli-cli captures frames)

## 1. OVERVIEW

The captures frames command lists the screenshots that a Vidshot capture saved, with their timestamps and absolute paths.

A caller uses it to pick a screenshot from a saved capture before opening the image file.

---

## 2. HOW IT WORKS

`muesli-cli captures frames` takes a capture ID, or the word `latest` for the newest capture. It prints `id`, `contactSheet` and `frames`.

Each element of `frames` is a `FeedbackCaptureKeyframe` that keeps `index`, `t`, `reason`, `eventIndex`, `markId`, `said` and `saidRange` from the manifest. The `file` field holds the absolute path of a saved image, not the relative path that the manifest stores.

The `load` step in `CapturesReader` drops a frame whose image is missing or unreadable and adds a warning that names the declared path. The payload keeps the order of the manifest keyframes. A capture that is still `recording` or `processing` also produces a warning that its artifacts may be incomplete.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/captures-command.swift` | Handler | line 277: CapturesFramesCommand declares the command and prints the frames payload |
| `native/muesli-native/sources/muesli-core/feedback-capture-context.swift` | Shared | Declares the keyframe fields that the payload carries |
| `native/muesli-native/sources/muesli-core/feedback-capture-store.swift` | Shared | Resolves bundle and artifact paths and reads the saved manifest |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/captures-cli-tests.swift` | Automated test | Runs the command on a fixture and checks the frame fields, the absolute path and the contact sheet path |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/captures-frames.md`
- Origin: upstream

Related references:
- [captures-get.md](captures-get.md) - Reads one capture summary and its paths
- [captures-zoom.md](captures-zoom.md) - Renders a bounded span of one capture
