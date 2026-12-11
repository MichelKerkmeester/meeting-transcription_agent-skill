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

### The Add row

When the field holds a name nobody has, the list ends with a row that reads `Add "Quillan Voss"`, with the typed text trimmed. The row shows only once the list has been read for the text now in the field, so it never offers a half-typed name. It stays hidden for an empty or blank field, when a listed person has the same name without regard to case or accents, and when the text is an address, a phone number, a numbered speaker label such as "Speaker 2" or a reserved label such as "Others". It takes the row style of the person rows, sits after the people and is reached with Down like a person row. With no matching people it takes the place of the "No one matches that search." line, in the same 64 point height, so the popover does not change size. Up and Down stop at the Add row as at any end of the list. With people listed the highlight stays on the first match, so Return still picks the best match, and a highlight on the Add row gives way to the best match once a read lists people. Return and a click both choose it, and Return never chooses it from a list that answers earlier text. An empty field draws the picker exactly as it was.

Choosing the row adds the typed name to the meeting's people and names the label after the new person in one write, the same write `muesli-cli speakers assign --create` makes, and closes the popover like a chosen person. The write checks the name again without regard to case or accents. When someone has it by then, or the write fails, the popover stays open, writes nothing and shows "Someone already has that name." or "That person could not be added." above "Cancel". Typing again clears the line.

### A chosen name

Picking a person writes an applied name for the label and locks it, so a later automatic pass leaves the name alone. The stored voice of the label on that route becomes a teaching sample for the person, so the voice is remembered. The name shows on the label at once, unless the stored name is empty or is only an address or a phone number. The saved transcript text does not change. A name that came from a stored voice carries a waveform mark with the text "Named from a stored voice". A name the user chose carries no mark. A person made from the Add row is a name the user chose, so it is locked and carries no mark. A name from a stored voice is not locked, so a later automatic pass can withdraw it.

### A name taken back or a save that fails

The item that reads "Not" and then the shown name says the person is not that speaker. The name goes from every route of the label and the stored voice stops teaching that person, so a later match does not propose the person for the label again. "Clear name" removes the shown name and stops the stored voice of the label from teaching that person. A failed change leaves the label as the store has it and shows "That change could not be saved." above the transcript. A failed read shows "Speaker names could not be loaded." and keeps the names already on screen.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Handler | line 745: MeetingSpeakerLabelMenu draws the label as the menu and owns the popover it opens |
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Shared | line 21: MeetingSpeakerNamesModel reads the names of one meeting and runs the three changes off the main actor |
| `native/muesli-native/sources/muesli-native-app/meeting-speaker-assignment-view.swift` | Handler | line 460: addRowName decides when the picker offers the Add row, and performAdd runs the write and turns a failure into the error line |
| `native/muesli-native/sources/muesli-core/speaker-assignment-service.swift` | Shared | line 31: assign refuses a reserved or unnumbered label and hands the chosen person to the store |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 829: confirmSpeaker writes the applied and locked name, records the voice print as teaching evidence and drops the same label on other routes |
| `native/muesli-native/sources/muesli-core/speaker-name-layer.swift` | Shared | line 114: isGenericSpeakerLabel decides which labels the layer can name |
| `native/muesli-native/sources/muesli-core/speaker-name-layer.swift` | Shared | line 62: newPersonNameProblem refuses an address, a number, a speaker label or a reserved label as a new person's name, for the Add row and for the command line's `--create` |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 864: confirmSpeakerAsNewPerson adds the typed name to the meeting's people and names the label in one transaction, and refuses a name someone has |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 3387: MeetingSpeakerLabelMenu sits on the speaker line of a transcript bubble beside the time of day |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-assignment-service-tests.swift` | Automated test | Checks that a chosen name is applied and locked, that it teaches the voice, and that a reserved or unnumbered label is refused |
| `native/muesli-native/tests/muesli-tests/speaker-meeting-view-tests.swift` | Automated test | Checks that a confirmed name reaches the meeting view and follows a rename |
| `native/muesli-native/tests/muesli-tests/speaker-view-render-tests.swift` | Automated test | Checks that the picker draws its empty state and a stored person after its search |
| `native/muesli-native/tests/muesli-tests/speaker-picker-add-person-tests.swift` | Automated test | Checks when the Add row shows and hides, that the keys and a click reach it, that Return never chooses it from stale rows, the write and its refusal of a taken name, the error line and that an empty field draws the picker as before |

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
