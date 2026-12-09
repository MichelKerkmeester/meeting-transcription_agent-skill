---
title: "Speaker names after a re-transcription"
description: "Re-transcribing a meeting renumbers its speakers, so the app matches names to voices again instead of keeping the labels they had."
trigger_phrases:
  - "speaker names after a re-transcription"
  - "re-transcription speaker names"
  - "names lost after re-transcription"
  - "assign a dropped name"
version: 1.0.0.0
---

# Speaker names after a re-transcription

## 1. OVERVIEW

Re-transcribing a meeting renumbers its speakers, so the app matches names to voices again instead of keeping the labels they had.

A user meets it in the transcript view of a meeting that was re-transcribed. The confirmed people the new transcript cannot place are listed above the transcript, under the heading "Not matched after re-transcription".

---

## 2. HOW IT WORKS

After the new transcript is built, `SpeakerRetranscriptionRemap` plans the speaker rows from the voices of the new pass. It never carries a label over, because a label can hold another voice after the renumbering. A confirmed person keeps a user row on the label whose voice still leads. A confirmed person whose voice only clears the suggestion floor becomes a suggestion again. A confirmed person whose voice matches nothing is dropped and listed by person. An automatic name is computed again from the new prints, so it lands on whichever label holds that voice. With voice memory on, a pass that hears no usable voice, as when every line reads "Multiple speakers", clears the names and keeps the stored prints. A plan that cannot be built or saved also keeps the new transcript and clears the names. Every confirmed person of a cleared meeting is listed as not matched.

The transcript view shows the dropped people under the heading "Not matched after re-transcription". Each row holds the person, an "Assign to…" menu and a dismiss button. The menu offers the numbered labels of the new transcript that carry no name yet, for example "Speaker 2" and "Local speaker 1", and it stays disabled when none is free. Choosing a label names it and the row leaves the list. The dismiss button carries the tooltip "Dismiss" and drops the row without changing a name. A row also goes away when the person gets a name anywhere else, because the list omits every person who holds an applied name in the meeting. A dismissal that cannot be saved shows "That change could not be saved."

With voice memory off a confirmed name still follows its voice to the new label. The app writes no automatic or suggested name for any other voice, and the meeting keeps no prints after the pass.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/speaker-retranscription-naming.swift` | Handler | line 14: SpeakerRetranscriptionNaming plans the new rows before the summary and applies them once the transcript is saved |
| `native/muesli-native/sources/muesli-native-app/speaker-retranscription-remap.swift` | Shared | line 10: SpeakerRetranscriptionRemap derives the rows from the voices of the new pass instead of its labels |
| `native/muesli-native/sources/muesli-native-app/meeting-dropped-speaker-names-view.swift` | Handler | line 135: MeetingDroppedSpeakerNamesList draws each unmatched person with the "Assign to…" menu and the dismiss button |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 150: droppedSpeakerNames holds the model the transcript view reads |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Runs the plan after diarization and again after the transcript and the notes are saved |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | Reads the unmatched people of a meeting and deletes one when the user dismisses it |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-retranscription-tests.swift` | Automated test | Checks a confirmed name that follows its voice to a renumbered label, a name that becomes a suggestion, a dropped name, a rejection that follows its voice and the cleared names of a failed plan |
| `native/muesli-native/tests/muesli-tests/speaker-retranscription-record-tests.swift` | Automated test | Checks the list of dropped people, the dismissal, the merge that moves an entry and that no voice data reaches the model |
| `native/muesli-native/tests/muesli-tests/speaker-dropped-name-record-tests.swift` | Automated test | Checks that a re-transcription records a dropped confirmed name and that naming that person clears the entry |
| `native/muesli-native/tests/muesli-tests/speaker-dropped-name-option-tests.swift` | Automated test | Checks which labels the "Assign to…" menu offers and that a name a label already carries is never overwritten |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/re-transcription-speaker-names.md`
- Origin: fork-added (speaker-identification)

Related references:
- [re-transcription.md](re-transcription.md) - Runs the recording through transcription again
- [name-a-speaker.md](name-a-speaker.md) - Gives a label of the transcript a person
- [../meeting-recording/voice-memory.md](../meeting-recording/voice-memory.md) - Stores the voices a re-transcription matches
