---
title: "Default join action"
description: "The default join action sets which of the three meeting actions is armed on the primary button of the meeting panel and on an upcoming card of the Today band."
trigger_phrases:
  - "default join action"
  - "default meeting join action"
  - "join and transcribe"
  - "transcribe only"
version: 1.0.0.0
---

# Default join action

## 1. OVERVIEW

The default join action sets which of the three meeting actions is armed on the primary button of the meeting panel and on an upcoming card of the Today band.

A person sets it in Settings, on the "Meetings" pane under "Meeting Notifications", in the "Default action" row. The stored action is used by the calendar notification panel and by the upcoming cards of the Today band on the Meetings list.

---

## 2. HOW IT WORKS

`MeetingJoinDefaultAction` holds `joinAndRecord`, `joinOnly` and `recordOnly`. `buttonLabel` gives the labels "Join & Transcribe", "Join Only" and "Transcribe Only", and `symbolName` gives the icon of each action. `fallback` is `joinAndRecord`, and `meetingJoinDefaultAction` on `AppConfig` starts from it, so an install without a saved value keeps "Join & Transcribe".

`resolved` picks the action that the prompt can run, from the two availability flags the panel passes. A prompt without a join link falls back to `recordOnly`, because a calendar event without a meeting link can still be transcribed. `availableAlternatives` returns the other actions that the prompt can run, and the panel puts them behind the chevron next to the primary button. An empty list leaves a plain single button.

`MeetingNotificationController` arms the primary button with the resolved action and runs the handler for it. On the Meetings list, `primaryAction` makes the resolved action the primary action of an upcoming card with a meeting link while nothing records: its label shows on the card and in the action bar with the Return key, and the other two sit in the action panel. While a recording runs or starts, `TodayEventPrimary` keeps the part of the default that does not record: "Join & Transcribe" and "Join Only" defaults offer "Join Only", a "Transcribe Only" default offers "Add to meetings", and the panel lists no action that would start a second recording. The row's caption in Settings reads "Used in notifications and on Today's upcoming meetings." Each one goes to the controller through `performJoinAction`. The value is saved in the config under `meeting_join_default_action`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-join-default-action.swift` | Shared | line 9: MeetingJoinDefaultAction declares the three actions, their labels and the fallbacks |
| `native/muesli-native/sources/muesli-native-app/meeting-notification-controller.swift` | Handler | line 67: show arms the primary button and fills the chevron dropdown |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 822: primaryAction arms an upcoming Today card with the resolved action |
| `native/muesli-native/sources/muesli-native-app/meetings-today-overview.swift` | Shared | line 202: TodayEventPrimary picks the card's action from the default and the recording state |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2329: meetingJoinDefaultAction stores the chosen action |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `meeting_join_action` menu labelled "Default meeting join action" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Default action" row in the "Meeting Notifications" section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Checks the resolved action, the dropdown alternatives, the labels and the saved default |
| `native/muesli-native/tests/muesli-tests/meeting-detail-chrome-tests.swift` | Automated test | Checks an upcoming card's action and alternatives with and without a recording running |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/meeting-join-action.md`
- Origin: upstream

Related references:
- [scheduled-meeting-notifications.md](scheduled-meeting-notifications.md) - Shows the reminder panel that carries this button
- [meeting-links-only.md](meeting-links-only.md) - Decides which events with a link reach the calendar surfaces
