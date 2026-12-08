---
title: "indic_mel_parity: Swift and Torch Mel Parity Scripts"
description: "Standalone scripts that dump a Swift mel spectrogram and a Torch mel spectrogram for one wav file, then compare the two arrays."
trigger_phrases:
  - "indic mel parity"
  - "mel spectrogram comparison"
  - "dump swift mel"
  - "dump torch mel"
version: 1.0.0.0
---

# indic_mel_parity: Swift and Torch Mel Parity Scripts

---

## 1. OVERVIEW

`indic_mel_parity/` holds standalone scripts that turn one 16 kHz wav file into a mel spectrogram on two paths and compare the results. `dump_torch_mel.py` runs a TorchScript preprocessor. `dump-swift-mel.swift` runs a vDSP implementation of the same front end. `compare_mels.py` reads both dumps and prints error metrics for the frames they share.

Both dump scripts write a fixed 80 by 1024 float array next to a real frame count, so the comparator can align the two outputs by column. `dump-swift-mel.swift` imports only `Accelerate` and `Foundation`. It reads its window and filter bank from a constants file.

---

## 2. KEY FILES

| File | Responsibility |
|---|---|
| `compare_mels.py` | Reads the Swift dump in `read_swift_bin`, aligns it with the Torch dump on overlapping frames, then prints `max_abs_error`, `mean_abs_error`, `rmse` and `cosine_similarity`. |
| `dump_torch_mel.py` | Decodes a 16 kHz wav, runs the TorchScript preprocessor, then writes `mel` and `real_frames` with `np.savez_compressed`. |
| `dump-swift-mel.swift` | Decodes a 16 kHz wav, builds mel frames with vDSP, then writes a `shape=80,1024 real_frames=` header and the float32 data. |

---

## 3. FLOW AND ENTRYPOINTS

The two dump scripts each produce one mel array for the same wav file. `compare_mels.py` reads both arrays and reports how far apart they are on the frames that both sides mark as real.

```text
16 kHz wav
   |
   +--> dump-swift-mel.swift --+
   |                           |
   +--> dump_torch_mel.py -----+
                               |
                               v
                        compare_mels.py
```

`compare_mels.py` compares the `min` of the two frame counts and 1024. It prints a note and returns when that count is 0.

| Entrypoint | File | Inputs |
|---|---|---|
| `main` | `compare_mels.py` | required flags `--torch`, `--swift` and `--label` |
| `main` | `dump_torch_mel.py` | required flags `--preprocessor`, `--audio` and `--out` |
| script body | `dump-swift-mel.swift` | wav path, output path, constants path |

`dump-swift-mel.swift` states this usage line for the argument order:

```bash
swift dump-swift-mel.swift input_16k.wav output.bin preprocessor_constants.bin
```

The script prints that line to stderr and exits with status 2 when it does not receive three arguments.

`read_wav` accepts 16-bit PCM audio and averages channels to mono. `readWav` accepts 16-bit PCM or 32-bit float and also averages channels to mono.

`SwiftMelSpectrogram` takes the window and filter bank from the constants file. The load step rejects a file that does not start with `IASRPC01` or whose sizes differ from `Config`. `Config` fixes `nFFT` at 512, `hopLength` at 160, `winLength` at 400, `nMels` at 80 and `melFrames` at 1_024. `compute` applies preemphasis, reflect padding, a windowed FFT and the filter bank, then centers and scales every mel row.

---

## 4. RELATED

- [`scripts` README](../README.md)
- [`ARCHITECTURE.md`](../../ARCHITECTURE.md)
- [fork README](../../fork/README.md) section 3 holds the test gate command.
