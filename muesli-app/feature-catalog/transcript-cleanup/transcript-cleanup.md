---
title: "AI transcript cleanup"
description: "The app sends a dictated transcript to a language model and inserts the cleaned reply in place of the raw words."
trigger_phrases:
  - "ai transcript cleanup"
  - "transcript cleanup"
  - "clean up my dictation"
  - "transcript_cleanup"
version: 1.0.0.0
---

# AI transcript cleanup

## 1. OVERVIEW

The app sends a dictated transcript to a language model and inserts the cleaned reply in place of the raw words.

A user meets the feature as the "AI transcript cleanup" switch in the "Dictation Cleanup" section of the "Dictations" settings pane. The stored value is `enablePostProcessor`.

---

## 2. HOW IT WORKS

### Core behavior

`TranscriptCleanupClient.clean` builds the request. `formatInput` wraps the transcript in a `<USER-INPUT>` block and adds an `<APP-CONTEXT>` block when app context exists. The system prompt gains guidance to use that context only for obvious transcription errors, names, acronyms and formatting intent, and never to copy it into the output unless the user dictated it. It then calls `generate`, which picks the transport from the selected backend: ChatGPT, OpenAI, Anthropic, OpenRouter, Ollama, LM Studio or a custom endpoint. The reply passes through `cleanOutput`, which trims the ends and collapses runs of blank lines.

An empty reply is accepted only when the dictated words carried a deletion cue. A reply that the output cleaner judges unusable raises `TranscriptCleanupError.rejectedOutput`. `postProcessDictationWithHostedBackend` turns a refused empty reply and a rejected output into a nil result, so the dictation keeps its raw words and the runtime applies `FillerWordFilter` instead.

Meeting transcripts do not go to the cleanup model. The recording path calls `cleanMeetingTranscript`, which removes engine artifacts and filler words.

### Settings

"Cleanup source" chooses the backend. The ChatGPT and OpenAI sources add a "Cleanup model" row and an account or API key row. They also add a "Thinking" row when the chosen model lists selectable efforts. The other hosted sources show their own key and model rows. "Cleanup preset" picks the instructions that travel with the transcript.

`setPostProcessorEnabled` clears the switch again when the chosen backend cannot run with the transcription model. When the on-device model is missing it clears the switch and offers "Choose Model…".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/transcript-cleanup-client.swift` | Shared | line 37: TranscriptCleanupClient sends the transcript to the selected backend and cleans the reply |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Handler | line 1510: finalizeDictationTranscript runs cleanup for a dictation and keeps the raw words when cleanup returns nil |
| `native/muesli-native/sources/muesli-native-app/qwen3-post-processor.swift` | Shared | line 44: Qwen3PostProcessorOutputCleaner strips model scaffolding and decides when the reply is unusable |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1258: dictationCleanupSettingsSection draws the switch and the cleanup rows in the "Dictations" pane |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4112: setPostProcessorEnabled checks the model and stores the switch value |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cleanup-formatting-tests.swift` | Automated test | Checks that `TranscriptCleanupClient.cleanOutput` keeps lists, paragraphs and inline spacing |
| `native/muesli-native/tests/muesli-tests/muesli-cleanup-v2-tests.swift` | Automated test | Checks that `TranscriptCleanupClient.cleanOutput` pulls spaces before punctuation and leaves relative paths alone |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/transcript-cleanup.md`
- Origin: upstream

Related references:
- [filler-words.md](filler-words.md) - Removes filler words when no cleanup reply is used
- [cleanup-prompts.md](cleanup-prompts.md) - Edits the preset that supplies the cleanup instructions
