---
title: "Default join action"
description: "The default join action sets which of the three meeting actions is armed on the primary button of the meeting panel and the Coming Up row."
trigger_phrases:
  - "default join action"
  - "default meeting join action"
  - "join and transcribe"
  - "transcribe only"
version: 1.0.0.0
---

# Default join action

## 1. OVERVIEW

The default join action sets which of the three meeting actions is armed on the primary button of the meeting panel and the Coming Up row.

A person sets it in Settings, on the "Meetings" pane under "Meeting Notifications", in the "Default action" row. The stored action is used by the calendar notification panel and by the "Coming Up" row in the app.

---

## 2. HOW IT WORKS

`MeetingJoinDefaultAction` holds `joinAndRecord`, `joinOnly` and `recordOnly`. `buttonLabel` gives the labels "Join & Transcribe", "Join Only" and "Transcribe Only", and `symbolName` gives the icon of each action. `fallback` is `joinAndRecord`, and `meetingJoinDefaultAction` on `AppConfig` starts from it, so an install without a saved value keeps "Join & Transcribe".

`resolved` picks the action that the prompt can run, from the two availability flags the panel passes. A prompt without a join link falls back to `recordOnly`, because a calendar event without a meeting link can still be transcribed. `availableAlternatives` returns the other actions that the prompt can run, and the panel puts them behind the chevron next to the primary button. An empty list leaves a plain single button.

`MeetingNotificationController` arms the primary button with the resolved action and runs the handler for it. The "Coming Up" row in `MeetingsView` builds the same split control through `joinActionControl` and sends each action to the controller. The value is saved in the config under `meeting_join_default_action`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-join-default-action.swift` | Shared | line 9: MeetingJoinDefaultAction declares the three actions, their labels and the fallbacks |
| `native/muesli-native/sources/muesli-native-app/meeting-notification-controller.swift` | Handler | line 67: show arms the primary button and fills the chevron dropdown |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 789: joinActionControl builds the same split control for the "Coming Up" row |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2363: meetingJoinDefaultAction stores the chosen action |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `meeting_join_action` menu labelled "Default meeting join action" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Default action" row in the "Meeting Notifications" section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Checks the resolved action, the dropdown alternatives, the labels and the saved default |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/meeting-join-action.md`
- Origin: upstream

Related references:
- [scheduled-meeting-notifications.md](scheduled-meeting-notifications.md) - Shows the reminder panel that carries this button
- [meeting-links-only.md](meeting-links-only.md) - Decides which events with a link reach the calendar surfaces
