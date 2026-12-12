---
title: "Voice notes"
description: "The Record Voice Note button records a note and saves its transcript in the history instead of pasting it into another app."
trigger_phrases:
  - "voice notes"
  - "record voice note"
  - "stop voice note"
  - "voice note transcript"
version: 1.0.0.0
---

# Voice notes

## 1. OVERVIEW

The Record Voice Note button records a note and saves its transcript in the history instead of pasting it into another app.

The button appears on the "Dictations" screen when the onboarding choice includes voice notes.

---

## 2. HOW IT WORKS

The button sits at the right end of the gray line under the search field of the Dictations screen, and the action panel offers "Record voice note" too. It reads "Record Voice Note" and changes to "Stop Voice Note" while `isVoiceNoteRecording` is true. It is disabled while a transcription runs. A click calls `toggleVoiceNoteRecording`.

`toggleVoiceNoteRecording` stops an active recording or starts `handleToggleStart` with the voice note output when dictation is idle. The app captures the microphone like ordinary dictation but does not type or paste into the frontmost app. On stop the app trims the transcript and `finishStandardDictationBookkeeping` inserts it into the history.

Hands-free dictation also records a voice note when the onboarding use case includes voice notes and not dictation, through `defaultDictationOutputMode`. In "Privacy mode" the app does not save the text. It shows "Temporary voice note" with "Done" and "Copy transcript" instead. An empty history says "Click Record Voice Note to capture your first note" for the voice note use case.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictations-view.swift` | Handler | line 222: voiceNoteButton switches between "Record Voice Note" and "Stop Voice Note" |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `toggleVoiceNoteRecording` starts or stops the note and `finishStandardDictationBookkeeping` saves the text |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `isVoiceNoteRecording` drives the button label and state |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `includesVoiceNotes` and `resolvedOnboardingUseCase` decide when the button and the empty prompt appear |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-app-formatting-tests.swift` | Automated test | Checks that a streaming voice note saves to history or shows a temporary preview in Privacy mode without pasting |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/voice-notes.md`
- Origin: upstream

Related references:
- [dictations-history.md](dictations-history.md) - Lists the saved dictations
- [dictation-paste.md](dictation-paste.md) - Inserts dictated text into the frontmost app
