---
title: "Vocabulary prompt for meeting models"
description: "A Whisper meeting model receives dictionary terms as prompt tokens for the audio it transcribes."
trigger_phrases:
  - "vocabulary prompt for meeting models"
  - "whisper meeting vocabulary"
  - "dictionary hint for whisper"
  - "meeting model vocabulary tokens"
version: 1.0.0.0
---

# Vocabulary prompt for meeting models

## 1. OVERVIEW

A Whisper meeting model receives dictionary terms as prompt tokens for the audio it transcribes.

A person does not set this prompt by hand. It follows the saved dictionary and reaches meeting transcription only. In this fork a Whisper meeting model gets a vocabulary prompt built from the personal dictionary.

---

## 2. HOW IT WORKS

The `setMeetingVocabularyTerms` method on `TranscriptionCoordinator` stores the term list. `transcribeMeeting` and `transcribeMeetingChunk` run the backend call inside `MeetingVocabulary.$activeHintTerms.withValue`, so the terms are visible for that meeting request. `transcribeDictation` does not publish them.

The `transcribe` method of `WhisperKitTranscriber` reads `MeetingVocabulary.activeHintTerms` when the loaded model exposes a tokenizer. `MeetingVocabulary.promptTokens` encodes each term with that tokenizer, drops tokens at or above `specialTokenBegin`, keeps whole terms and stops at `hintTokenBudget`. A non-empty result becomes `decodeOptions.promptTokens`.

`hintTerms` builds the list from each entry's `targetWord`, so a replacement spelling is what reaches the model. The controller sets the terms when a meeting starts and when a meeting is re-transcribed. The audio import controller sets them for an imported recording.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/whisper-cpp-backend.swift` | Shared | line 9: WhisperKitTranscriber adds the vocabulary hint to the decode options of a Whisper transcription |
| `native/muesli-native/sources/muesli-native-app/meeting-vocabulary.swift` | Shared | `promptTokens` keeps whole terms inside the token budget |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | `setMeetingVocabularyTerms` stores the terms and the meeting routes publish `activeHintTerms` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Supplies `hintTerms` at meeting start and at re-transcription |
| `native/muesli-native/sources/muesli-native-app/audio-file-import-controller.swift` | Handler | Supplies `hintTerms` for an imported recording |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-vocabulary-tests.swift` | Automated test | Checks the token budget and that meeting routes carry the hint while dictation does not |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/whisper-meeting-vocabulary.md`
- Origin: fork-added (meeting-custom-words)

Related references:
- [meeting-custom-words.md](meeting-custom-words.md) - Dictionary in meeting transcripts
- [matching-threshold.md](matching-threshold.md) - Matching threshold
