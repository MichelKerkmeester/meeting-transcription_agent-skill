---
title: "Meetings screen"
description: "The Meetings screen lists meetings and opens one when the user selects its row."
trigger_phrases:
  - "meetings screen"
  - "meetings list"
  - "open a meeting"
  - "coming up meetings"
version: 1.0.0.0
---

# Meetings screen

## 1. OVERVIEW

The Meetings screen lists meetings and opens one when the user selects its row.

The user opens it from the "Meetings" item in the sidebar. The page header also reads "Meetings".

---

## 2. HOW IT WORKS

The browser has a "Coming Up" section for calendar events when the calendar returns upcoming events. It shows a banner for the active live meeting and the meeting count above a list of meeting rows. A row shows the title, the formatted start time, the duration for a meeting that is not a Granola import, the folder breadcrumb when the meeting sits in a different folder and a preview. The preview shows the manual notes of a meeting that is not completed, else the formatted notes, or the transcript when there are none. Selecting a row calls `showMeetingDocument` and the browser is replaced by the meeting detail page.

A segmented control switches between "Meetings" and "People". The "People" side shows the people directory. The floating button shows "Quick Note" on hover or focus and calls `startQuickNoteMeeting`. The "Import" menu offers "Audio file…" and "Granola…", the "Templates" button opens the meeting templates manager and dropping an audio file on the page calls `importAudioFileFromURL`.

An empty folder shows "No meetings in this folder". An origin filter with no rows shows "No meetings from this Mac" or "No meetings from iPhone".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 245: MeetingsView builds the browser, the header and the list of meeting rows |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `showMeetingsHome` sets the selected folder and the route, and `showMeetingDocument` sets the selected meeting and the route |
| `native/muesli-native/sources/muesli-native-app/meeting-list-item-view.swift` | Handler | `MeetingListItemView` renders each row with its metadata, preview and row actions |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks browser defaults and the route into a meeting document |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meetings-screen.md`
- Origin: upstream

Related references:
- [meeting-filters.md](meeting-filters.md) - Filters and sorts the meeting list
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
