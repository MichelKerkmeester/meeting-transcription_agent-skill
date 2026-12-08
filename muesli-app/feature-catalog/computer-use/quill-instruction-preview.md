---
title: "Quill instruction preview"
description: "The Quill instruction preview shows the transcribed instruction below the notch while the edit is still running."
trigger_phrases:
  - "quill instruction preview"
  - "quill transcript preview"
  - "quill parsing instruction"
  - "what quill heard"
version: 1.0.0.0
---

# Quill instruction preview

## 1. OVERVIEW

The Quill instruction preview shows the transcribed instruction below the notch while the edit is still running.

The user meets it while Quill parses a spoken request, before the answer or the pasted text appears. The text is display only.

---

## 2. HOW IT WORKS

### Core behavior

`QuilInstructionPreview` transcribes the recorded instruction on a utility task and calls the display closure with the trimmed text. It stores the `requestID` of the current turn and drops a result whose identifier no longer matches, so a late transcript cannot reach the screen.

`availableText` holds the text that arrived and `isPending` reports a running preview. `stop` returns only text that is already available and never waits for the transcription. `stopUnlessOwned` leaves the preview running while a paste or an answer still owns the turn.

`start` takes a `timeout` that defaults to 10 seconds. At the deadline the preview stops and a late result is ignored. A failed transcription publishes nothing and does not stop the edit.

`QuilRecordedAudio` keeps the recording until the edit and the preview both stop reading it.

### Where it appears

The controller starts the preview when Quill sends the audio directly to the model. It transcribes through `finish` from `QuillQuestionRecognition` or through `transcribeQuilDisplayAudio` in preview mode. The display closure calls `showQuilInstruction`, which writes the text into the notch instruction. When the answer request already owns the turn, the same text updates the question instead.

`availableText` also supplies the question shown with the answer. The controller stops the preview when the panel is dismissed.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/quil-instruction-preview.swift` | Shared | line 38: QuilInstructionPreview owns the preview task, the deadline and the identity checks |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Starts the preview for a direct audio turn and reads `availableText` when the answer completes |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | `showQuilInstruction` writes the preview text into the notch instruction |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | `transcribeQuilDisplayAudio` transcribes the recording for the preview |
| `native/muesli-native/sources/muesli-native-app/quill-question-recognition.swift` | Shared | `finish` returns the recognized question when the live session is reused |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/quil-transformation-tests.swift` | Automated test | Checks the preview start, the deadline, the stop result and the late result rules |
| `native/muesli-native/tests/muesli-tests/content-privacy-tests.swift` | Automated test | Checks `QuilRecordedAudio` under content privacy |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/quill-instruction-preview.md`
- Origin: upstream

Related references:
- [quill-assistant.md](quill-assistant.md) - Quill assistant window
- [quill-rewrite.md](quill-rewrite.md) - Quill rewrites selected text
