---
title: "Transcript beside the indicator"
description: "Hovering the recording indicator during a meeting shows a compact live transcript panel beside it."
trigger_phrases:
  - "transcript beside the indicator"
  - "floating transcript"
  - "show meeting transcript on hover"
  - "meeting transcript panel"
version: 1.0.0.0
---

# Transcript beside the indicator

## 1. OVERVIEW

Hovering the recording indicator during a meeting shows a compact live transcript panel beside it.

A user sees it while a meeting records and uses its header to open the notes, pause or resume, hide the panel or copy the transcript.

---

## 2. HOW IT WORKS

`FloatingIndicatorController` owns a `FloatingMeetingTranscriptPanelController` and shows the panel when the pointer rests on the recording pill. The notch indicator hosts its own instance with `usesNotchBackground` set. `FloatingMeetingTranscriptPlacement` puts the panel on the side with room next to the indicator. It applies `screenInset` and clamps the frame to the visible screen.

The header shows "Live transcript" as a button that opens the meeting notes. It also shows a dot with "Live" or "Paused", a pause button with the help text "Pause meeting" or "Resume meeting", a chevron that hides the panel and a copy control. The body lists the captions in order and opens at the bottom.

The panel uses a 360 by 320 point frame from `panelSize`. `FirstMouseHostingView` accepts the first click. `FloatingMeetingTranscriptInteraction` maps a click in the header to dismiss, copy, open meeting or toggle pause by its horizontal position. The "Show transcript on hover" toggle in the Meetings settings pane hides the panel when it is off.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/floating-meeting-transcript-panel.swift` | Handler | line 120: FloatingMeetingTranscriptPanelController hosts the panel and routes its clicks |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | line 312: meetingTranscriptPanel shows the panel beside the floating indicator |
| `native/muesli-native/sources/muesli-native-app/notch-indicator-controller.swift` | Handler | line 229: meetingTranscript hosts the notch variant of the panel |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `meeting_hover_transcript` toggle |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/qol-tests.swift` | Automated test | Checks header click routing, placement and copy text for the floating panel |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/floating-transcript.md`
- Origin: upstream

Related references:
- [live-transcript.md](live-transcript.md) - Shows captions in the meeting Live tab
- [pause-resume-recording.md](pause-resume-recording.md) - Pauses and resumes the recording
