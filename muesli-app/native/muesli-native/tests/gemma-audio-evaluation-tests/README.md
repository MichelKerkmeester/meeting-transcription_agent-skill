---
title: "Gemma Audio Evaluation Tests: Encoder Frontend And Parity Checks"
description: "Tests for the Gemma audio frontend, parity comparator and encoder, with local model and reference fixture gates."
trigger_phrases:
  - "gemma audio evaluation tests"
  - "gemma audio frontend checks"
  - "gemma audio encoder parity"
version: 1.0.0.0
---

# Gemma Audio Evaluation Tests: Encoder Frontend And Parity Checks

---

## 1. OVERVIEW

`gemma-audio-evaluation-tests/` holds the tests for the `GemmaAudioEvaluation` target. The package manifest declares it as the `GemmaAudioEvaluationTests` test target and names `GemmaAudioEvaluation` as its dependency. The file imports `Foundation`, `MLX` and `Testing` and uses `@testable import GemmaAudioEvaluation`.

The suite checks the audio frontend, the parity comparator and the encoder. The model and reference checks read paths from environment variables and run only when their gate conditions hold. The suite is declared `@Suite(.serialized)`. Its `init()` sets `GPU.metallib` from `MUESLI_MLX_EVAL_METALLIB` when present and sets `Memory.cacheLimit`.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `gemma-audio-evaluation-tests.swift` | Declares the `GemmaAudioEvaluationTests` suite. It holds the frontend checks, the comparator checks, the encoder smoke checks and the reference parity checks. |

---

## 3. TEST ENTRYPOINTS

These tests have no environment gate.

| Test | What it checks |
|---|---|
| `silenceAndFrameBoundaries` | Feature shape and mask for silence at frame boundaries. It expects `GemmaAudioError` for empty input, NaN input and a 48000 sample rate. |
| `waveformAgainstScalarDFT` | Compares `GemmaAudioFeatures().extract` output with an independent scalar Double DFT and mel filterbank built in the test. |
| `parityComparatorRejectsBadResults` | `GemmaAudioParity.compare` counts a mismatch and throws for NaN and shape mismatch. |
| `backendControlDoesNotExcuseCorruption` | `GemmaAudioParity.assessBF16BackendControl` fails for a corrupt native result, a corrupt baseline and a mismatched mask. |
| `bf16BiasRoundsAfterAddition` | `GemmaAudioEncoder.projectedWithBias` rounds after adding the bias and keeps a small residual that `matmul` plus bias loses. |

The remaining tests use an environment gate.

| Test | Enable condition |
|---|---|
| `savedEncoderSmoke` | `MUESLI_GEMMA_AUDIO_SMOKE_MODEL` is set. |
| `originalE2BEncoderSmoke` | `MUESLI_GEMMA_AUDIO_E2B_MODEL` is set. |
| `bf16OriginalBackendEnvelope` | `MUESLI_GEMMA_AUDIO_BF16_CONTROL` is set. |
| `originalOperationDiagnostics` | `MUESLI_GEMMA_AUDIO_OPERATIONS` is set. |
| `trustedEncoderReferenceParity` | `MUESLI_GEMMA_AUDIO_REQUIRE_PARITY` is `1` and `MUESLI_GEMMA_AUDIO_BF16_CONTROL` is unset. |

`savedEncoderSmoke` verifies SHA-256 hashes for the model weights and the config file, then builds `GemmaAudioEncoder` from the `audio_tower.` tensors. `originalE2BEncoderSmoke` requires `MUESLI_GEMMA_AUDIO_E2B_SHA256` and `MUESLI_GEMMA_AUDIO_E2B_CONFIG_SHA256` and loads the tower with the `.huggingFace` layout. `bf16OriginalBackendEnvelope` reads `MUESLI_GEMMA_AUDIO_REFERENCE` and `MUESLI_GEMMA_AUDIO_MODEL` and calls `GemmaAudioParity.runBF16BackendControl`. `trustedEncoderReferenceParity` reads the same two paths and calls `GemmaAudioParity.run`. `bf16OriginalBackendEnvelope` and `trustedEncoderReferenceParity` write JSON metrics under `MUESLI_GEMMA_AUDIO_METRICS_DIR` when it is set. `originalOperationDiagnostics` loads the tower with the `.mlx` layout and calls `encoder.compareOperations`, on CPU when `MUESLI_GEMMA_AUDIO_DIAGNOSTIC_CPU` is `1`.

Section 3 of the [fork README](../../../../fork/README.md) holds the test gate command.

---

## 4. RELATED

- [muesli-native README](../../README.md)
- [ARCHITECTURE.md](../../../../ARCHITECTURE.md)
- [fork README](../../../../fork/README.md)
