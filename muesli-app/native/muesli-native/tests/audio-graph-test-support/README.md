---
title: "Audio Graph Test Support"
description: "Objective-C test target with an AVAudioEngine subclass that records graph operations and raises exceptions at selected calls."
trigger_phrases:
  - "audio graph test support"
  - "fault injecting audio engine"
  - "test input node"
  - "audio engine test double"
version: 1.0.0.0
---

# Audio Graph Test Support

---

## 1. OVERVIEW

`audio-graph-test-support/` holds the Objective-C sources of the `AudioGraphTestSupport` target. It provides `MuesliFaultInjectingAudioEngine`, an `AVAudioEngine` subclass for tests. The engine records each operation in a private array. It exposes the names through `operations` and raises `NSException` when `failingOperations` contains the operation name.

`inputNode` returns a private `MuesliTestInputNode`, a test double because `AVAudioInputNode` cannot be constructed independently. The node reports each call to the engine and tracks tap state. The package manifest sets the target path to `tests/audio-graph-test-support` and the public headers path to `include`. It also lists `AudioGraphTestSupport` in the dependencies of the MuesliTests target.

---

## 2. DIRECTORY TREE

```text
audio-graph-test-support/
+-- AudioGraphTestSupport.m      # Engine and node implementations
+-- include/
|   `-- AudioGraphTestSupport.h  # Public engine interface
`-- README.md
```

---

## 3. KEY FILES

| File | Responsibility |
|---|---|
| `AudioGraphTestSupport.m` | Implements `MuesliFaultInjectingAudioEngine` and the private `MuesliTestInputNode`. The engine records `prepare`, `start` and `stop`. The node records `read`, `install` and `remove` through the engine. The node raises when a tap is already installed or when a tap is removed while the engine runs. |
| `include/AudioGraphTestSupport.h` | Declares `MuesliFaultInjectingAudioEngine` with the `failingOperations`, `operations` and `hasInstalledTap` properties. |

---

## 4. VALIDATION

Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 5. RELATED

- [README of the folder above](../../README.md)
- [Architecture document](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
