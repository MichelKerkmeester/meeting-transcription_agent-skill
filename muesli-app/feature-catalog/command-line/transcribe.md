---
title: "Transcribe an audio file"
description: "The transcribe command turns a local audio file into text with a local model and prints text, Markdown or JSON."
trigger_phrases:
  - "transcribe an audio file"
  - "muesli-cli transcribe"
  - "transcribe mp3 to text"
  - "save transcript as meeting"
version: 1.0.0.0
---

# Transcribe an audio file (muesli-cli transcribe)

## 1. OVERVIEW

The transcribe command turns a local audio file into text with a local model and prints text, Markdown or JSON.

A person runs it on a recording they already have, such as a weekly planning call, to get a transcript without opening the app.

---

## 2. HOW IT WORKS

### Reading the file

`muesli-cli transcribe <file>` accepts only the extensions in `supportedExtensions`: `m4a`, `mp4`, `wav` and `mp3`. `validate()` throws "Unsupported audio file extension. Supported extensions: mp3, mp4, m4a, wav." for anything else. `run()` reports a path that does not exist as a not found error. Its fix names the accepted extensions.

### Transcription

The command hands the file to `MuesliAudioTranscriptionPipeline.run`. The pipeline prepares a temporary WAV through `MuesliAudioFilePreparer`. It transcribes that WAV with `RoutingAudioTranscriber` and the `--model` value and then trims the text. It stops with an input error when no speech is left. Progress lines go to standard error.

The default `--model` is `parakeet-unified`. `granite-speech-4.1` and `voxtral-mini` are additional values, reach the `mlx-speech` backend and need the MLX shader library. `--dictionary` loads a JSON file through `loadCustomWords` and applies its entries to the transcript. An entry set that empties the transcript is an input error. The payload counts words with `DictationStore.countWords`.

### Output and saving

`--format` chooses `text`, `markdown` or `json`. The `json` form wraps `TranscribeJSONPayload` in the success envelope. `--output` creates the parent folder and writes the text there, otherwise the text goes to standard output.

`--summarize` asks the configured summary backend. A failure becomes a warning instead of an error. `--save-meeting` migrates the database, copies the audio into the `meeting-recordings` folder and inserts a meeting with the template id `cli-audio-import`. A failed copy becomes a warning and the meeting is still inserted. The title comes from `--title`, else from the file name.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/transcribe-command.swift` | Handler | line 30: graniteSpeech41 declares `--model granite-speech-4.1` and voxtralMini declares `--model voxtral-mini` |
| `native/muesli-native/sources/muesli-cli/transcribe-command.swift` | Handler | line 133: TranscribeCommand declares the options and writes the chosen format |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 10: CLIContext resolves the support folder and the store the pipeline writes to |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 6033: countWords counts the words reported in the payload |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `transcribeRejectsUnsupportedExtension` and `dictionaryOptionParses` exercise `TranscribeCommand` parsing |
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `transcribeEnumsAcceptDocumentedValues` checks the `--model` and `--format` values |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/transcribe.md`
- Origin: fork-changed (mlx-speech-models)

Related references:
- [model-terms.md](model-terms.md) - Reads and accepts the MedASR terms
- [meetings-list.md](meetings-list.md) - Lists the meetings a saved import joins
