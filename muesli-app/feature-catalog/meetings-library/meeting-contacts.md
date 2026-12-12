---
title: "Save a participant as a contact"
description: "The participants menu opens a sheet that writes a new person to Apple Contacts and attaches that person to the meeting."
trigger_phrases:
  - "save a participant as a contact"
  - "create new contact"
  - "add a meeting participant to contacts"
  - "save contact"
version: 1.0.0.0
---

# Save a participant as a contact

## 1. OVERVIEW

The participants menu opens a sheet that writes a new person to Apple Contacts and attaches that person to the meeting.

A user meets it from the "Create New Contact…" item in the "Add person" menu of a meeting.

---

## 2. HOW IT WORKS

The people popover of a meeting, opened with "Edit people…" (Shift-Command-P), holds the participants control. Its "Add person" menu lists "Enter a name…", "Choose from Contacts…" and "Create New Contact…". The last item presents a sheet titled "Create New Contact" with a "First name", a "Last name" and an "Email" field.

"Save Contact" stays disabled until the first or the last name holds a non-blank value. While the write runs the sheet shows "Saving to Contacts…" and blocks the interactive dismissal, while "Cancel" stays enabled.

`MeetingContactCreator.create` requests Contacts access, adds a `CNMutableContact` to the default container and returns a `MeetingParticipantDraft` built by `MeetingContactIdentity`. A refused permission shows the alert "Couldn't Save Contact" with an "Open System Settings" button. The participants view then attaches the returned person to the meeting.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-contact-creator.swift` | Shared | line 47: MeetingContactCreator writes the contact and returns the participant draft |
| `native/muesli-native/sources/muesli-native-app/new-meeting-contact-view.swift` | Handler | The "Create New Contact" sheet with its three fields and its save button |
| `native/muesli-native/sources/muesli-native-app/meeting-participants-view.swift` | Handler | The "Add person" menu and the attach call that adds the new person to the meeting |
| `native/muesli-native/sources/muesli-native-app/meeting-contact-identity.swift` | Shared | Builds the participant snapshot from the saved contact |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-contact-identity-tests.swift` | Automated test | Checks that `NewMeetingContactDraft` requires a name and trims the saved fields |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-contacts.md`
- Origin: upstream

Related references:
- [meeting-participants.md](meeting-participants.md) - Adds the people of a meeting to the detail view
- [people-directory.md](people-directory.md) - Browses the people of the meetings
