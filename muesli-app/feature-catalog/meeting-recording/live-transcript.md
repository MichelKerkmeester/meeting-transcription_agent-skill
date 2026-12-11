---
title: "Live transcript"
description: "The Live tab of a recording meeting shows committed captions and provisional streaming tails while speech is transcribed."
trigger_phrases:
  - "live transcript"
  - "live captions"
  - "meeting live transcript"
  - "captions while recording"
version: 1.0.0.0
---

# Live transcript

## 1. OVERVIEW

The Live tab of a recording meeting shows committed captions and provisional streaming tails while speech is transcribed.

A user opens the active meeting and selects "Live" next to "Notes". The view shows the speaker, the time and the text of each caption while the meeting continues.

---

## 2. HOW IT WORKS

While a meeting records, the controller appends each transcribed chunk to `liveMeetingTranscript` and each streaming tail to `liveMeetingPartialYou` or `liveMeetingPartialOthers`. In this fork the dictionary is applied to each committed line before it is appended. `LiveTranscriptView` turns the committed lines into bubbles with the speaker and the time. It shows the partial tails in dashed bubbles above them. A remote caption whose voice matches a known person shows that name followed by "(provisional)" in place of "Others", while voice memory and the "Show live speaker names" setting are on. The name is display only, so copy, checkpoints and the saved meeting keep "Others".

The list runs newest first and stays at the newest caption while the user remains near the top. When the user scrolls away to read history, new captions wait and a "New messages" button appears at the top of the view.

The "Copy" button copies the committed transcript plus both partial tails and shows "Copied" for a moment. An empty view reads "Waiting for speech…". The "Live transcript model" row in the Meetings settings pane selects the streaming caption model. "Off" leaves only the committed captions.

While a meeting records, the notes and the live transcript share the pane side by side. `usesRecordingSideBySide` compares the content width with 880 points at the current zoom step, so the two panes appear from that width up and the switch lands at the same point in the layout at every zoom, while a narrower window falls back to the "Notes" and "Live" tabs with one pane at a time.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/live-transcript-view.swift` | Handler | line 234: LiveTranscriptView renders the live caption list and its copy control |
| `native/muesli-native/sources/muesli-native-app/live-transcript-view.swift` | Handler | line 129: LiveTranscriptPresentationModel appends new captions to the message rows |
| `native/muesli-native/sources/muesli-native-app/live-transcript-view.swift` | Handler | line 439: LiveProvisionalSpeakerNames keeps a display-only name for each remote line a voice match recognized |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 84: LiveTranscriptSection passes the saved transcript prefix and the live text to the view |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Appends transcribed chunks and streaming tails to the app state |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 243: liveMeetingTranscript holds the committed live text |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Live transcript model" row in the Meetings settings pane |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/recording-ux-tests.swift` | Automated test | Checks that the Live view holds its viewport while updates wait |
| `native/muesli-native/tests/muesli-tests/qol-tests.swift` | Automated test | Checks that copy text includes committed lines and both partial tails |
| `native/muesli-native/tests/muesli-tests/recording-side-by-side-tests.swift` | Automated test | Checks the content width that splits the recording pane, the width below it and the zoom that moves the threshold |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/live-transcript.md`
- Origin: fork-changed (meeting-custom-words)

Related references:
- [floating-transcript.md](floating-transcript.md) - Shows the transcript beside the recording indicator
- [speaker-labels.md](speaker-labels.md) - Labels each caption with its speaker
- [live-speaker-names.md](live-speaker-names.md) - Guess a live speaker name from the voice
