---
title: "People directory"
description: "The people view of the meetings screen lists the people of the meetings and opens the meetings that each person attended."
trigger_phrases:
  - "people directory"
  - "people view"
  - "meetings view people"
  - "browse meeting people"
version: 1.0.0.0
---

# People directory

## 1. OVERVIEW

The people view of the meetings screen lists the people of the meetings and opens the meetings that each person attended.

A user meets it on the "Meetings" screen, where the "Meetings view" picker switches between "Meetings" and "People".

---

## 2. HOW IT WORKS

The "People" side of the picker shows a "Search people…" field and the people of the meetings. Typing filters the list through the people search of `GlobalSearchWorker`. An empty result shows "No people found."

Choosing a person shows the name, the email address when the person has one, and the meetings that person attended. "Show more meetings" appends the next page. Choosing a meeting opens it through `showMeetingDocument`.

The same view lists "Possible duplicates" pairs with a "Review" button. A merge asks "Merge these people?" and keeps the name the user picks. A "Merged people" disclosure lists the earlier merges with an "Undo" button. The merge moves the voice prints and the speaker names of the person it removes onto the person it keeps, so the name in a transcript follows the merge. The undo moves them back, except a row that was removed after the merge. A name that was cleared, rejected, withdrawn by the matcher, removed by an undo of a review or deleted with its meeting is not given back to the person it came from.

Each person row starts with a `PeopleMonogram`, a round badge that shows the initials of the name, so a long list has a shape to scan by. A search, a meeting load or a merge that fails writes a `PeopleErrorLine` under the list, a line with a warning triangle and the reason, so the failure never rests on color alone. The global search panel draws the person rows of its "People" scope as one-line rows with the initials of the name.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 1264: MeetingPeopleDirectory holds the search field, the person list and the merge review that the "Meetings view" picker switches to |
| `native/muesli-native/sources/muesli-native-app/global-search-worker.swift` | Shared | `duplicatePeople`, `mergePeople` and `undoPeopleMerge` behind the directory |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `searchMeetingPeople`, `duplicateMeetingPeople`, `mergeMeetingPeople` and `undoMeetingPeopleMerge` |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1453: moveSpeakerRows moves the voice prints and the speaker names onto the kept person, copies the rejections and journals the rows for the undo |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1541: restoreSpeakerRows returns the moved voice prints, names and dropped name entries to their own people when the merge is undone |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `showMeetingDocument` opens the meeting a person attended |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-participant-store-tests.swift` | Automated test | Checks the people search, the duplicate pairs, a merge and its undo |
| `native/muesli-native/tests/muesli-tests/speaker-merge-dropped-undo-tests.swift` | Automated test | Checks that a merge undo returns a dropped name to its own person, that a dismissed name stays dismissed and that deleting a meeting removes the record |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/people-directory.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [meetings-screen.md](meetings-screen.md) - The meetings screen that carries the picker
- [meeting-participants.md](meeting-participants.md) - Adds the people that the directory lists
- [people-page.md](people-page.md) - The people page, its merges and the undo
