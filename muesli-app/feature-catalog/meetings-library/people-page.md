---
title: "People page"
description: "The People page lists the voices this Mac remembers and holds the switches that name speakers in meetings."
trigger_phrases:
  - "people page"
  - "stored voices"
  - "voice memory page"
  - "people sidebar destination"
version: 1.0.0.0
---

# People page

## 1. OVERVIEW

The People page lists the voices this Mac remembers and holds the switches that name speakers in meetings.

A user opens it from the "People" item in the sidebar. The default order puts that item directly after "Meetings" and directly before "Chat". The page header also reads "People".

---

## 2. HOW IT WORKS

### The sidebar item and the header

The sidebar row reads "People" and uses the `person.text.rectangle` symbol. `SidebarOrder.tabs` restores a saved order, drops duplicates and appends a destination that the saved order does not name, so an order saved before the page existed shows "People" at the end of the list. Dragging the row or choosing "Move up", "Move down" and "Reset sidebar order" writes the saved order. The page header reads "People" above the note "Voices this Mac remembers, so speakers in your meetings can be named."

### The three switches

The "Speaker names" section holds the rows "Remember voices", "Name speakers automatically" and "Show live speaker names". Each row also shows a one-line description of what the switch keeps or shows. Each row renders the setting definition that Settings renders, so a change here writes the same config field as a change on the Settings page.

### The voices

The "Voices" section lists a row for each person who has a stored voice. A row shows the name and a line with the sample count, the words "last heard" and the date. A row shows the name the store holds, so a person whose only name is an address or a phone number shows that address or number here. Choosing a row opens the samples of that person. Until the first read finishes, the section shows a small progress indicator. A finished read with no voices shows "No voices yet. Use Who is this on a speaker label in a meeting, and voice memory keeps a sample to recognize that person later.", or "Voice memory is off. Turn on Remember voices above to keep voice samples." when "Remember voices" is off. A first read that fails shows no list and the page adds "Voices could not be loaded." at the end. A later read that fails keeps the list on screen with that note, and choosing a person keeps the note. While the page is shown, a name or a voice changed elsewhere, at a meeting's stop, in a meeting view or in a review, reloads the list and the open person's samples.

### Unnamed voices and the sections below

The "Unnamed voices" section appears only while some voices have no name. Its note reads "Name a voice from its speaker label in the meeting." A row shows the meeting title, the speaker label and the date, and "Open meeting" opens that meeting. The list keeps the 20 most recent rows. When more exist, a note above them reads "Showing the 20 most recent." Below it, "Older meetings" offers "Review older meetings" with a "Review…" button, and a finished review adds the row "Undo last review" with the button "Undo" below it, "Calibration" shows the threshold table, a small progress indicator while it waits for the People read or the first replay, the note "Calibration needs confirmed voice samples from at least two meetings." or the note "Calibration could not be computed." when that read fails, and "Forget all voices" asks "Forget all voices?" before it deletes. A failed "Forget all voices" leaves the selected person, the sample list and the calibration table as they were and adds "Voices could not be forgotten.".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/people-view.swift` | Handler | line 9: PeopleView builds the header, the three switch rows, the voice lists and the sections that lead to the rest of the page |
| `native/muesli-native/sources/muesli-native-app/people-view.swift` | Handler | line 169: lastReviewRow draws "Undo last review" once a review finished and shows the caption of an undo that failed |
| `native/muesli-native/sources/muesli-native-app/people-view-model.swift` | Shared | line 70: PeopleViewModel reads the people and the unnamed voices and holds the load, error and calibration state |
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | line 11: SidebarOrder keeps the saved order that decides where "People" sits |
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | line 552: sidebarItem draws the navigation row that opens a destination, with its drag source and its reorder menu |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Routes the "People" destination to `PeopleView` |
| `native/muesli-native/sources/muesli-native-app/person-voice-detail-view.swift` | Handler | line 221: ForgetAllVoicesButton holds the "Forget all voices" control and its confirmation |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/people-view-model-tests.swift` | Automated test | Checks the people list with its sample counts, an unnamed voice row, a forgotten voice, the calibration summary and that each switch writes the same config field as Settings |
| `native/muesli-native/tests/muesli-tests/people-sidebar-order-tests.swift` | Automated test | Checks that "People" sits between "Meetings" and "Chat", that an older saved order gains it at the end and that it moves like any other destination |
| `native/muesli-native/tests/muesli-tests/speaker-people-page-tests.swift` | Automated test | Checks the failed first read, the sample read error that clears on a new selection, the 20 row limit on unnamed voices, a failed forget that keeps the selection, and a failed forget that keeps the calibration summary |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/people-page.md`
- Origin: fork-added (people-page)

Related references:
- [voice-samples.md](voice-samples.md) - The samples a person row opens
- [older-meeting-speaker-review.md](older-meeting-speaker-review.md) - The review the "Review…" button opens
- [voice-match-calibration.md](voice-match-calibration.md) - The threshold table the calibration section shows
