---
title: "Automatic speaker naming"
description: "A finished meeting or an imported audio file names a speaker label after the person whose confirmed voice the label matches."
trigger_phrases:
  - "automatic speaker naming"
  - "name speakers automatically"
  - "speaker matched by voice"
  - "voice match at stop"
version: 1.0.0.0
---

# Automatic speaker naming

## 1. OVERVIEW

A finished meeting or an imported audio file names a speaker label after the person whose confirmed voice the label matches.

A user meets it in the transcript of a finished meeting and in the Settings switch "Name speakers automatically".

---

## 2. HOW IT WORKS

A saved meeting runs the pass at stop before its summary. An imported audio file matches its labels for the summary before its meeting is saved, and it stores the samples and names once the meeting is saved. The saved transcript keeps its generic labels. The pass runs only while the "Remember voices" switch is on. A label needs at least 3 seconds of speech to be considered. A confirmed sample counts only when its own label carried at least 10 seconds of speech. The app config sets the suggest floor at 0.50, the automatic floor at 0.60 and the margin at 0.05. The "Name speakers automatically" switch in Settings decides whether a label at or above the automatic floor takes the name or waits as a suggestion. A lead of less than the margin over the runner up leaves the label unnamed.

One person may name only one label, so the strongest claim wins and the other labels of that person stay unnamed. A person already fixed to a label of the meeting is not proposed for a second one. A new pass skips a label that holds a locked name. An automatic write never changes a locked row. A failing store never blocks the meeting or its summary. A person the user rejected for a label is never proposed for that label again.

The labels "You", "Others", "Local speaker", "Multiple speakers" and "Unknown speaker" are never named. Only a confirmed name teaches. A capture stores every print unconfirmed and without a person, so a label enters the samples of a person only after a user confirms that name for it. A name that waits as a suggestion leaves the transcript on its generic label.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/speaker-voiceprint-matcher.swift` | Shared | line 31: SpeakerVoiceprintMatcher scores each label against the confirmed samples and returns no name, a suggestion or an automatic name |
| `native/muesli-native/sources/muesli-core/speaker-voiceprint-matcher.swift` | Shared | line 105: `reservedLabels` holds the labels that are never named |
| `native/muesli-native/sources/muesli-native-app/speaker-identity-capture.swift` | Shared | line 113: `thresholds(from:)` copies the floors and the margin from the app config into the matcher |
| `native/muesli-native/sources/muesli-native-app/speaker-stop-naming.swift` | Shared | line 20: `captureThenName` runs the naming pass of a stopped meeting and renders the names into the transcript the summary reads |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | `personVoiceSamples` returns confirmed samples only. `writeSpeakerAssignment` leaves a locked row alone for an automatic write |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2511: `speakerSuggestSimilarity` holds the default suggest floor beside the other voice defaults |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Carries the "Name speakers automatically" switch with the setting id "speaker_auto_naming" |
| `native/muesli-native/sources/muesli-native-app/audio-file-import-controller.swift` | Handler | line 144: `importAudioFile` names the labels of an import in the summary and stores the prints of the saved meeting |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-voiceprint-matcher-tests.swift` | Automated test | Names `SpeakerVoiceprintMatcher` and checks the suggest floor, the automatic floor, the margin, a rejection, a locked label, a reserved label and the one person per label rule |
| `native/muesli-native/tests/muesli-tests/speaker-stop-naming-tests.swift` | Automated test | Names `SpeakerStopNaming` and checks the name a save applies, voice memory off, automatic naming off, a failing store and the import preview |
| `native/muesli-native/tests/muesli-tests/speaker-capture-confirmed-sample-tests.swift` | Automated test | Checks that a capture keeps a confirmed sample on its label and stores the labels beside it |
| `native/muesli-native/tests/muesli-tests/speaker-naming-rule-tests.swift` | Automated test | Checks the reserved local speaker label and the label reading of a transcript that carries carriage returns |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/automatic-speaker-naming.md`
- Origin: fork-added (speaker-identification)

Related references:
- [voice-memory.md](voice-memory.md) - The stored voices this pass matches against
- [speaker-name-suggestions.md](../meetings-library/speaker-name-suggestions.md) - The proposals a match leaves for review
- [name-a-speaker.md](../meetings-library/name-a-speaker.md) - Confirms the name that teaches a voice
