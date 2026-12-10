---
title: "Voice samples of a person"
description: "Choosing a person on the People page shows the stored voice samples of that person, which can be played or deleted one by one."
trigger_phrases:
  - "voice samples of a person"
  - "play a voice sample"
  - "delete a voice sample"
  - "person voice samples"
version: 1.0.0.0
---

# Voice samples of a person

## 1. OVERVIEW

Choosing a person on the People page shows the stored voice samples of that person, which can be played or deleted one by one.

A user meets it on the People page, under "Voices", where each row opens the samples of one person.

---

## 2. HOW IT WORKS

Choosing a person in the "Voices" list brings that person's samples in place of the page lists. The view shows the name, a line that counts the samples, and a card under the heading "Voice samples" with one row per sample. The card also holds the loading and the empty state, and a failed read hides the heading. Until the sample list has loaded, that line counts the samples the person row holds, so an unfinished read and a failed one never say "0 voice samples". A row shows the meeting title, then a second line with the speaker label, the length of speech and the date the sample was stored. A play button and a trash button end each row, with the hover help "Play sample" and "Delete this sample". A finished read with nothing stored says "No voice samples are stored for this person."

A row plays the stored part of the meeting recording. `SpeakerSamplePlayer` takes the stored start and end, pulls them inside the recording that is still on disk, starts at the first bound and stops itself when the span has played. Only one sample plays at a time, so starting another stops the one before. The button turns into a stop control while the file opens, and the hover help then says "Stop sample". A stop pressed while the file opens or right after the sound starts silences the sample at once. A recording that is not kept leaves the note "The recording of this meeting is not kept, so this sample cannot play." A file that cannot be read leaves "The recording of this meeting could not be read." A sample with no stored start and end, or a range outside the file, leaves "This sample has no playable range in the recording." When the sound output refuses to start, the row drops its stop control and leaves "The sound output could not start, so this sample cannot play." A note stays under its row until a later play succeeds or the user leaves the person.

The trash button asks "Delete this voice sample?" and the dialog says "The meeting and its transcript stay as they are." It offers "Delete sample" and "Cancel". A delete removes that one sample and then rebuilds the automatic names the sample backed. The deleted row leaves the list at once, even when the read that follows fails. When no sample of the person is left, the automatic name goes and the label may take the next voice that matches. While voice memory is on, a second stored sample can keep the name and the score follows the samples that remain. While it is off, the matcher does not run and the automatic names of that person are removed. A name a user confirmed stays as it is. The sample removal and the name changes are one write, so a failure leaves both as they were. Deleting the last sample of a person also closes the person and returns to the page lists. A delete that fails says "That sample could not be deleted." in a note under the view. The "People" button at the top stops the sound and returns to the page lists.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/person-voice-detail-view.swift` | Handler | line 10: PersonVoiceDetailView shows the sample rows, the play and stop controls and the delete confirmation of one person |
| `native/muesli-native/sources/muesli-native-app/people-view-model.swift` | Handler | line 321: deleteSample removes one sample, reads the person's samples again and keeps a failure message for the page |
| `native/muesli-native/sources/muesli-native-app/speaker-sample-player.swift` | Shared | line 88: playableRange decides from the kept recording whether a stored range can play |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 203: removeVoiceSample deletes a sample and rebuilds the automatic names it backed in one transaction |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 570: meetingIDsWithAutomaticNames lists the meetings where the matcher, not a user, named the person |
| `native/muesli-native/sources/muesli-native-app/people-view.swift` | Handler | Shows the detail view in place of the page lists and shows the error note for a failed delete |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-sample-player-tests.swift` | Automated test | Checks the range pulled inside the file, a missing recording, a missing stored range, a range past the end of the file and a file that is not audio |
| `native/muesli-native/tests/muesli-tests/speaker-sample-removal-tests.swift` | Automated test | Checks that deleting the only sample behind an automatic name removes that name, that the label then matches the next clear voice, that a second sample keeps the name and that a confirmed name survives |
| `native/muesli-native/tests/muesli-tests/speaker-sample-removal-atomic-tests.swift` | Automated test | Forces a failing rename and checks that the sample and its automatic name stay as they were |
| `native/muesli-native/tests/muesli-tests/speaker-playback-export-tests.swift` | Automated test | Checks that a silent sample starts and stops, that the file opens and the sound starts off the main thread, that a stop while the file opens keeps it silent and that a stop while the sample starts silences it |
| `native/muesli-native/tests/muesli-tests/speaker-people-page-tests.swift` | Automated test | Checks that a failed sample read keeps its note and clears it when another person is selected |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/voice-samples.md`
- Origin: fork-added (people-page)

Related references:
- [people-page.md](people-page.md) - The page that lists the people and opens their samples
- [name-a-speaker.md](name-a-speaker.md) - Teaches the voice that a stored sample keeps
- [forget-voices.md](forget-voices.md) - Deletes every sample of a person at once
