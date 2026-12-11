---
title: "Calendar auto-record"
description: "Calendar auto-record starts a meeting recording when a calendar event with a join link begins, and asks first when a call may already be active."
trigger_phrases:
  - "calendar auto-record"
  - "auto-record calendar meetings"
  - "start recording from a calendar event"
  - "automatic meeting recording"
version: 1.0.0.0
---

# Calendar auto-record

## 1. OVERVIEW

Calendar auto-record starts a meeting recording when a calendar event with a join link begins, and asks first when a call may already be active.

A person turns it on in Settings, on the "Meetings" pane under "Recording", with the "Auto-record calendar meetings" switch. In this fork, calendar auto-record also acts on an event that has already started, up to `autoRecordGracePeriod` after its start.

---

## 2. HOW IT WORKS

With `autoRecordMeetings` on, `checkUpcomingCalendarNotifications` on `MuesliController` asks `autoRecordCandidates` in `ScheduledMeetingNotificationPolicy` for the events that qualify. A candidate must pass `isJoinableMeeting`, so it needs a `meetingURL`, and it must not be all-day or hidden. The call passes `autoRecordGracePeriod`, so an event that started up to that window before the check still qualifies. An event that has ended is dropped.

For each new candidate the app calls `autoRecordDecision`. A running recording stays as it is. A detected call, or a call assertion that reports a meeting, gives `askBeforeRecording` and a panel titled "Meeting already active" with the split button of the default join action. A failed assertion read leaves the value unknown and gives the same decision, with the title "Confirm transcription". When neither a detected call nor a call assertion is present the app starts the meeting recording at once and marks the event as handled.

While a recording runs, `markLateAutoRecordEventsHandled` adds the events from `lateAutoRecordEvents` to `autoRecordedCalendarEventIDs`. Those are the events that started after `startPromptGracePeriod` and before `autoRecordGracePeriod`, so they do not open a second prompt.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/scheduled-meeting-notification-policy.swift` | Shared | line 80: lateAutoRecordEvents lists the late events a running recording marks as handled |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4872: markLateAutoRecordEventsHandled marks the late events as handled while a recording runs |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2355: autoRecordMeetings stores the switch |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `auto_record_meetings` toggle labelled "Auto-record calendar meetings" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Recording" section with the "Auto-record calendar meetings" row |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Checks the auto-record candidates, the late event window and the recording decision |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/calendar-auto-record.md`
- Origin: fork-changed (late-calendar-auto-record)

Related references:
- [scheduled-meeting-notifications.md](scheduled-meeting-notifications.md) - Reminds about a meeting before the recording starts
- [auto-record-detected.md](auto-record-detected.md) - Auto-records a detected call instead of a calendar event
