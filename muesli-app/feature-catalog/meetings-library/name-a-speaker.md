---
title: "Name a speaker"
description: "The speaker label of a meeting transcript works as a menu that names the person who spoke."
trigger_phrases:
  - "name a speaker"
  - "who is this speaker"
  - "click a speaker label"
  - "clear a speaker name"
version: 1.0.0.0
---

# Name a speaker

## 1. OVERVIEW

The speaker label of a meeting transcript works as a menu that names the person who spoke.

A user meets it in the transcript of a meeting, where every transcript line shows its speaker label above the text.

---

## 2. HOW IT WORKS

### The speaker label

The label on a transcript line is the menu, and it shows the system menu chevron so it reads as one. Only a numbered label carries it, as in "Speaker 1" or "Local speaker 2". A label that reads "You", "Others", "Local speaker", "Multiple speakers" or "Unknown speaker" gets no menu. The label shows the name the meeting holds for that speaker, and the menu stays reachable on the named label. The menu holds "Who is this…". When the label holds an applied name, a separator follows. Below it sit two items. The first puts the word "Not" before the shown name. The second reads "Clear name". Right after a switch to another meeting, the labels show no names until that meeting's names are read, so a menu never writes to the meeting shown before.

### The picker

"Who is this…" opens a popover headed "Who is Speaker 1?" for the label it sits on. The field "Search people" lists the people of the meetings and takes the keyboard focus when the popover opens. The search waits 200 milliseconds after the last keystroke and asks for up to 50 names. The list grows by one 32 point row per name up to 8 rows, then scrolls. A full read of 50 names ends with the line "Showing 50. Type to narrow.". A checkmark sits beside the person the label already holds. One highlight follows both the pointer and the keys, and a finished read puts it on the first name. Up and Down move it and stop at the ends. Return picks the highlighted name, but only from the names read for the text now in the field, so a Return typed during the 200 millisecond wait never picks from the list of the earlier text. Keys are ignored while an input method is composing. Escape and "Cancel" close the popover. Until the first search lands, the list shows a small progress indicator. An empty list then reads "No people yet. Add people to a meeting first." or "No one matches that search.". A failed read of the list reads "People could not be loaded.".

### A chosen name

Picking a person writes an applied name for the label and locks it, so a later automatic pass leaves the name alone. The stored voice of the label on that route becomes a teaching sample for the person, so the voice is remembered. The name shows on the label at once, unless the stored name is empty or is only an address or a phone number. The saved transcript text does not change. A name that came from a stored voice carries a waveform mark with the text "Named from a stored voice". A name the user chose carries no mark. A name from a stored voice is not locked, so a later automatic pass can withdraw it.

### A name taken back or a save that fails

The item that reads "Not" and then the shown name says the person is not that speaker. The name goes from every route of the label and the stored voice stops teaching that person, so a later match does not propose the person for the label again. "Clear name" removes the shown name and stops the stored voice of the label from teaching that person. A failed change leaves the label as the store has it and shows "That change could not be saved." above the transcript. A failed read shows "Speaker names could not be loaded." and keeps the names already on screen.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Handler | line 565: MeetingSpeakerLabelMenu draws the label as the menu and owns the popover it opens |
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Shared | line 21: MeetingSpeakerNamesModel reads the names of one meeting and runs the three changes off the main actor |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign refuses a reserved or unnumbered label and hands the chosen person to the store |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 829: confirmSpeaker writes the applied and locked name, records the voice print as teaching evidence and drops the same label on other routes |
| `native/muesli-native/sources/muesli-core/speaker-name-layer.swift` | Shared | line 96: isGenericSpeakerLabel decides which labels the layer can name |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2681: MeetingSpeakerLabelMenu sits on the speaker line of a transcript bubble beside the time of day |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-assignment-service-tests.swift` | Automated test | Checks that a chosen name is applied and locked, that it teaches the voice, and that a reserved or unnumbered label is refused |
| `native/muesli-native/tests/muesli-tests/speaker-meeting-view-tests.swift` | Automated test | Checks that a confirmed name reaches the meeting view and follows a rename |
| `native/muesli-native/tests/muesli-tests/speaker-view-render-tests.swift` | Automated test | Checks that the picker draws its empty state and a stored person after its search |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/name-a-speaker.md`
- Origin: fork-added (speaker-identification)

Related references:
- [speaker-name-suggestions.md](speaker-name-suggestions.md) - Proposed names that wait above the transcript for review
- [transcript-view.md](transcript-view.md) - The transcript whose lines carry the speaker label
- [../meeting-recording/speaker-labels.md](../meeting-recording/speaker-labels.md) - Where the generic labels come from
