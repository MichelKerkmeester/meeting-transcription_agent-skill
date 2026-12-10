---
title: "Meeting folders"
description: "Meeting folders group meetings into a tree of named folders that the sidebar shows."
trigger_phrases:
  - "meeting folders"
  - "new meeting folder"
  - "new subfolder"
  - "move meeting to folder"
version: 1.0.0.0
---

# Meeting folders

## 1. OVERVIEW

Meeting folders group meetings into a tree of named folders that the sidebar shows.

The user meets folders in the "Meetings" section of the sidebar. Each folder row shows its name and its meeting count.

---

## 2. HOW IT WORKS

The sidebar header offers "New Meeting Folder". `createNewFolder` calls `createFolder` with "New Folder", expands the Meetings section and starts a rename field. The context menu on a folder row offers "New Subfolder", "Rename" and "Delete", plus "Move to Top Level" for a nested folder. `createNewSubfolder` passes the parent folder id to the store.

A folder row calls `showMeetingsHome`. The browser then lists the meetings returned by `recentMeetings`, which includes meetings in descendant folders. `meetingCounts` counts each folder together with all folders below it.

The folder button on a meeting row opens a popover with "Unfiled", every folder breadcrumb and "New Folder...". A choice calls `moveMeeting`. Deleting a folder moves its meetings to unfiled and reparents its subfolders to the deleted folder's parent or to the top level.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 4910: createFolder inserts a folder row with an optional parent |
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | `createNewFolder` and `createNewSubfolder` create a folder and start its rename field |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `createFolder`, `createSubfolder`, `moveMeeting` and `deleteFolder` call the store and refresh app state |
| `native/muesli-native/sources/muesli-native-app/meeting-list-item-view.swift` | Handler | `folderMenuButton` moves a meeting and can create a folder for it |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Covers folder creation, nesting, reparenting, deletion and meeting moves |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-folders.md`
- Origin: upstream

Related references:
- [meetings-screen.md](meetings-screen.md) - Lists meetings and opens one
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
