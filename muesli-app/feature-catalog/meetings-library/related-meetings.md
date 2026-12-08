---
title: "Related meetings"
description: "The meeting detail lists the other meetings that share at least one participant with the open meeting."
trigger_phrases:
  - "related meetings"
  - "meetings with shared people"
  - "other meetings with the same people"
version: 1.0.0.0
---

# Related meetings

## 1. OVERVIEW

The meeting detail lists the other meetings that share at least one participant with the open meeting.

A user meets it under the notes of an open meeting, where the section titled "Meetings with shared people" appears.

---

## 2. HOW IT WORKS

`RelatedMeetingsSection` sits below the notes and stays hidden while the list is empty. Each row shows the meeting title, the shared names and the start time.

Choosing a row calls `showRelatedMeeting`, which reads the meeting again and opens it only while the origin meeting stays selected. "Show more" reveals the rest of the loaded rows or requests the next page.

`relatedMeetings` in the store joins the participants of the open meeting against the participants of the other meetings. It skips suppressed participants and deleted meetings. It orders the meetings with the most shared people first.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 2452: RelatedMeetingsSection renders the list, its "Show more" button and its navigation |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `relatedMeetings` reads the rows and `showRelatedMeeting` opens the chosen one |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | The participant join, the suppression filter and the ordering |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | `RelatedMeeting` carries the identifier, the title, the start time and the shared names |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-participant-store-tests.swift` | Automated test | Checks that related meetings use stable identities and ignore removed participants |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/related-meetings.md`
- Origin: upstream

Related references:
- [meeting-participants.md](meeting-participants.md) - The people that decide which meetings are related
- [meeting-detail.md](meeting-detail.md) - The meeting detail view that shows the section
