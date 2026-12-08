---
title: "Qwen3 ASR: CoreML Transcription"
description: "What the Qwen3-ASR folder of MuesliCore owns, from mel spectrogram extraction to decoded transcript."
trigger_phrases:
  - "qwen3 asr folder"
  - "qwen3 asr transcription"
  - "qwen3 mel spectrogram"
version: 1.0.0.0
---

# Qwen3 ASR: CoreML Transcription

---

## 1. OVERVIEW

`qwen3-asr/` holds the Qwen3-ASR speech recognizer that compiles inside the MuesliCore library target. It turns 16 kHz mono audio into a mel spectrogram. A CoreML audio encoder and a CoreML decoder then produce plain text.

`MuesliQwen3AsrConfig` holds the shapes and the token IDs. `MuesliQwen3AsrModels` loads the CoreML models, the embedding weights and the vocabulary. `MuesliQwen3AsrManager` runs one transcription. `MuesliQwen3StreamingManager` calls that manager for audio that arrives in chunks.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `LICENSE-Apache-2.0` | Apache License 2.0 text. The header of each source file points here for the license terms. |
| `qwen3-asr-config.swift` | `MuesliQwen3AsrConfig` constants for the audio window, the mel bins, the encoder and decoder shapes, the token IDs and the generation limits. Also declares the `MuesliQwen3AsrConfig.Language` enum with its `englishName`. |
| `qwen3-asr-manager.swift` | `MuesliQwen3AsrManager` actor. Owns `loadModels` and the `transcribe` overloads. Runs the audio encoder, the prompt build, the embedding merge and the decoder loop. |
| `qwen3-asr-models.swift` | `MuesliQwen3AsrModels` loads the CoreML models, the embedding weights and the vocabulary. Also declares `MuesliQwen3AsrVariant`, `MuesliQwen3EmbeddingWeights`, `MuesliQwen3AsrError` and the private `MuesliQwen3ModelFiles` file names. |
| `qwen3-rope.swift` | `MuesliQwen3RoPE` precomputes cos and sin tables for decoder positions up to `maxCacheSeqLen`. `fill` copies one position into destination buffers and `computeRange` returns a contiguous range. |
| `qwen3-streaming-manager.swift` | `MuesliQwen3StreamingManager` actor. Buffers audio, calls `transcribe` on the `chunkSeconds` interval and returns updates. Declares `MuesliQwen3StreamingConfig` and `MuesliQwen3StreamingResult`. |
| `whisper-mel-spectrogram.swift` | `MuesliQwen3WhisperMelSpectrogram` computes the mel spectrogram from samples. Uses a periodic Hann window, a precomputed DFT matrix and an HTK mel filterbank. Reuses its buffers across frames. |

---

## 3. FLOW AND BOUNDARIES

Every transcription follows the same path from samples to text.

```text
audio [Float] at 16 kHz mono
        |
        v
mel extraction        MuesliQwen3WhisperMelSpectrogram
        |
        v
audio encoding        audioEncoder -> audio features
        |
        v
prompt build          chat template token IDs
        |
        v
embedding merge       MuesliQwen3EmbeddingWeights
        |
        v
decoder loop          decoderStateful plus MuesliQwen3RoPE
        |
        v
text assembly         String transcript
```

`MuesliQwen3AsrManager` owns the steps. It pads each mel window to `melWindowSize` frames, sends it to `audioEncoder` under the `mel_input` input name and reads `audio_features`. `buildPromptTokens` writes the chat template token IDs from `MuesliQwen3AsrConfig`. `embedAndMerge` looks up embeddings with `MuesliQwen3EmbeddingWeights` and swaps audio token positions for audio features.

`generate` prefills the decoder with `createPrefillMask` and then steps one token at a time with `createDecodeMask`. Position inputs come from `computeRange` and `fill` on `MuesliQwen3RoPE`. `argmaxFromLogits` picks each token with `vDSP_maxvi`. `decodeTokens` maps token bytes to a `String` and trims whitespace. New tokens stop at `maxCacheSeqLen` minus the prompt length. A token in `eosTokenIds` also ends the loop.

| Boundary | Rule |
|---|---|
| Imports | The files import `Accelerate`, `CoreML`, `Foundation` and `OSLog` only. No file here imports another folder of the app. |
| Package | The folder compiles inside the MuesliCore target. The package manifest places this source tree in that target and gives it a ZIPFoundation dependency plus a sqlite3 link. This folder imports neither. |
| Downloads | `download` hands the cache directory to `ManagedASRModelPlans.qwen3ASRInt8` and `ManagedASRModelDownloader.downloadIfNeeded`, which live outside this folder. It rejects the f32 variant with `MuesliQwen3AsrError.downloadUnavailable`. |
| Hardware | `unsupportedHardware` guards the embedding weights on a build target that is not arm64. |
| Shared state | `MuesliQwen3WhisperMelSpectrogram` reuses mutable buffers. Its doc comment marks the class as not thread-safe and not `Sendable`. `MuesliQwen3AsrManager` creates one instance in `init`. |
| Availability | `MuesliQwen3AsrModels`, `MuesliQwen3AsrManager` and `MuesliQwen3StreamingManager` declare `@available(macOS 15, iOS 18, *)`. The package platform is macOS 14.2. |

The `audioSamples` overloads throw `MuesliQwen3AsrError.audioTooLong` when the sample count passes `maxAudioSeconds`. `transcribe` resolves the `language` argument through `MuesliQwen3AsrConfig.Language` and keeps automatic detection when the lookup returns nil.

`MuesliQwen3StreamingManager` is a wrapper. `addAudio` appends to `audioBuffer` and returns a result only after `minAudioSeconds` of audio and `chunkSeconds` since the last call. `finish` transcribes the remaining audio, returns `MuesliQwen3StreamingResult` with `isFinal` set and calls `reset`.

---

## 4. RELATED

- [muesli-core README](../README.md): the folder above this one.
- [ARCHITECTURE.md](../../../../../ARCHITECTURE.md): how this folder fits the app.
- [fork README](../../../../../fork/README.md): the build command and the test gate command in its section 3.
