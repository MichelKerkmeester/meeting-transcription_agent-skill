---
title: "Live speaker names"
description: "While a meeting records, a remote line of the live transcript can carry the name of a person as a provisional label."
trigger_phrases:
  - "live speaker names"
  - "provisional speaker name"
  - "name speakers while recording"
  - "live transcript speaker name"
version: 1.0.0.0
---

# Live speaker names

## 1. OVERVIEW

While a meeting records, a remote line of the live transcript can carry the name of a person as a provisional label.

A user meets it in the live transcript of the running meeting, in the meeting view and in the floating transcript panel.

---

## 2. HOW IT WORKS

### The line it shows on

The live transcript labels the system audio line "Others" and the microphone line "You", and a provisional name is looked up only for a line whose label is "Others". The bubble shows the name in place of the label, before the time of day, with the suffix " (provisional)" after it. A line that is still streaming carries no name. A line that carries one shows the help text "Live guess. The saved transcript is named after the meeting ends." when the pointer rests on it.

### Chunks and voices

Live names run only when the switches "Show live speaker names" and "Remember voices" are both on, and the people with their voice samples are read once as the meeting starts. By default each system chunk of at least 1.5 seconds is embedded once through the diarizer as a single voice, and a chunk that transcribed to no text is skipped. At most 2 chunks wait on an embedding at once, and a chunk that arrives while they do skips naming.

### The name on the line

By default the embedding joins the closest group at or above 0.60, otherwise it opens a candidate. A candidate becomes a voice of the meeting at 3 chunks or 8 seconds of speech. The table holds at most 32 groups. A full table reuses the least recently touched candidate, and a chunk that would need a new group is dropped when all 32 are voices. Every confirmed voice is matched in one call with the same matcher the saved meeting uses, and a suggestion counts like an automatic match. The name comes from the people read at start and must be non-empty and must not be only an address or a phone number.

### Failures and what is kept

Live names also need the diarizer. Without a loaded diarizer no line gets a name and no failure is counted. A failed embedding skips its own chunk. Three failures in a row turn live names off for the meeting, and a success starts the count again. Nothing is written, so the checkpoints and the saved meeting keep "Others", and the stop path drops the names. When the final system diarization returns segments, the stop path also logs one line with the number of chunks that were embedded and how many of those held two diarized speakers with more than 0.5 seconds of speech each. That line carries numbers only.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/live-speaker-naming.swift` | Shared | line 80: LiveSpeakerNaming embeds each system chunk, groups it into a voice of the meeting and matches the confirmed voices against the people read at start |
| `native/muesli-native/sources/muesli-core/live-speaker-grouper.swift` | Shared | line 13: LiveSpeakerGrouper decides when a candidate becomes a voice of the meeting |
| `native/muesli-native/sources/muesli-core/system-chunk-purity.swift` | Shared | line 8: SystemChunkPurity counts the chunks that carry two diarized speakers |
| `native/muesli-native/sources/muesli-native-app/live-transcript-view.swift` | Handler | line 427: LiveProvisionalSpeakerNames keys a name to the transcript line the live bubble reads |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | line 1708: embedSpeakerAudio embeds one chunk as a single voice through the diarizer |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | line 461: begin starts live naming with the meeting, and the stop path calls finish |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 9118: onProvisionalSpeaker records the name for the running session |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/live-speaker-naming-tests.swift` | Automated test | Checks the two switches, a candidate that becomes a named voice, the chunk length and backlog skips, one failed embedding, three failures in a row, the names dropped at finish and the purity count |
| `native/muesli-native/tests/muesli-tests/live-speaker-grouper-tests.swift` | Automated test | Checks when a candidate becomes a voice, the group cap, the degenerate embeddings and the scale invariance |
| `native/muesli-native/tests/muesli-tests/live-provisional-speaker-names-tests.swift` | Automated test | Checks the line key of a recorded name, that only an "Others" line reads it and that clear drops every name |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/live-speaker-names.md`
- Origin: fork-added (speaker-identification)

Related references:
- [live-transcript.md](live-transcript.md) - The live transcript that shows the name
- [automatic-speaker-naming.md](automatic-speaker-naming.md) - Names the saved meeting after it stops
- [voice-memory.md](voice-memory.md) - The stored voices a live name is matched against
