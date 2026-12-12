---
title: "Meeting participants"
description: "The meeting participants control lists the people attached to a meeting and lets the user add, remove and find them."
trigger_phrases:
  - "meeting participants"
  - "add people to a meeting"
  - "find participants"
  - "meeting attendees"
version: 1.0.0.0
---

# Meeting participants

## 1. OVERVIEW

The meeting participants control lists the people attached to a meeting and lets the user add, remove and find them.

The user opens it with "Edit people…" (Shift-Command-P) on a meeting page, where it opens under the gray meta line that names the people, and meets the control itself in the compact quick note header.

---

## 2. HOW IT WORKS

The control reads "Add people" when the meeting has no participants. Otherwise it shows the first participant name, with a "+N" count when more people are attached. Clicking opens a "People" popover that lists each participant with a remove button.

The "Add person" menu offers "Enter a name…", "Choose from Contacts…" and "Create New Contact…". A typed name is attached as a manual participant. A chosen contact is resolved through `MeetingContactResolver` and attached with `attachMeetingParticipant`. Attaching or removing a person posts `.meetingParticipantsDidChange` and the view reloads.

The "Find participants" button sends part of the transcript and manual notes to the configured provider. Each suggestion shows an info button for its excerpt, an "Add" menu with "Add as new person" or a matching person and a dismiss button. The popover discloses "AI may send part of this meeting to your provider."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-participants-view.swift` | Handler | line 21: MeetingParticipantsView shows the control, the popover and the suggestion actions |
| `native/muesli-native/sources/muesli-native-app/meeting-contact-resolver.swift` | Shared | `MeetingContactResolver` resolves a contact through the contacts store before it is attached |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Reads and writes participants off the main actor and posts the change notification |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `attachMeetingParticipant` and `removeMeetingParticipant` store the people rows |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-participant-store-tests.swift` | Automated test | Covers attach, remove, suggestions and merge behavior |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-participants.md`
- Origin: upstream

Related references:
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
- [people-directory.md](people-directory.md) - Browses the people found in meetings
