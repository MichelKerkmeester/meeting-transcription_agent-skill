---
title: "Record origin badge"
description: "The record origin badge marks a dictation or meeting that came from an iPhone, an iPad or a Granola import."
trigger_phrases:
  - "record origin badge"
  - "record source filter"
  - "from iphone"
  - "imported from granola badge"
version: 1.0.0.0
---

# Record origin badge

## 1. OVERVIEW

The record origin badge marks a dictation or meeting that came from an iPhone, an iPad or a Granola import.

The badge appears in the dictation rows, in the meeting list and in the header of an open meeting. A "Record source" picker narrows the lists to "All", "This Mac" or "From iPhone".

---

## 2. HOW IT WORKS

`SyncOriginDisplay` maps a dictation source of "ios" to "iOS" after trimming and lowercasing. It maps a Granola import to "Imported from Granola" and an iOS meeting to "iOS", and it returns no label for every other source.

`SyncOriginBadge` draws the label in a small monospaced text on a rounded background and shows the help text that `SyncOriginDisplay` returns for the source. The timeline row falls back to "Mac" with the help "Recorded on this Mac" when no badge applies.

`RecordOriginPicker` is a segmented picker titled "Record source" with the help "Filter by the device where the recording was created". It appears only while `showsDeviceOriginFilter` is true, which needs a known iPhone or iPad companion or mobile origin history. Its choices set the timeline, dictation or meeting origin filter.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sync-origin-display.swift` | Shared | line 7: SyncOriginDisplay maps a source to its badge label and help text |
| `native/muesli-native/sources/muesli-native-app/timeline-view.swift` | Handler | Shows the badge on a timeline meeting row and falls back to Mac |
| `native/muesli-native/sources/muesli-native-app/dictation-row-view.swift` | Handler | line 71: syncOriginBadgeLabel reads the badge for a dictation row |
| `native/muesli-native/sources/muesli-native-app/meetings-list-layout.swift` | Handler | line 30: MeetingsListLogic adds the label as a tag on a meeting list row |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | Shows the badge in the header of an open meeting |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 307: showsDeviceOriginFilter decides when the picker is offered |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks the iOS badge label for a dictation source and a meeting source |

---

## 4. SOURCE METADATA

- Group: Export and hooks
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `export-and-hooks/sync-origin.md`
- Origin: upstream

Related references:
- [icloud-sync.md](icloud-sync.md) - Moves the text records through the private iCloud database
- [iphone-bridge.md](iphone-bridge.md) - Pairs a phone or tablet with the same sync
