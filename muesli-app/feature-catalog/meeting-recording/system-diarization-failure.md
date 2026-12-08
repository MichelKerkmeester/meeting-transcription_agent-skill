---
title: "Speaker labeling failure signal"
description: "When speaker labeling of the system audio fails, the meeting writes the reason to stderr and appends it to a log file in the support folder."
trigger_phrases:
  - "speaker labeling failure signal"
  - "system diarization failed"
  - "meeting diarization failure log"
  - "why are all speakers labelled others"
version: 1.0.0.0
---

# Speaker labeling failure signal

## 1. OVERVIEW

When speaker labeling of the system audio fails, the meeting writes the reason to stderr and appends it to a log file in the support folder.

In this fork, a failure of system audio speaker labeling is written to stderr and to a log file. A user sees the effect in the transcript of that meeting, where the remote lines keep the label "Others".

---

## 2. HOW IT WORKS

After capture stops, the meeting session hands the system audio file to `diarizeSystemAudio`. When that call throws, the session writes `[meeting] system diarization failed: ` with the privacy description of the error to stderr and calls `MeetingSessionDiagnostics.recordSystemDiarizationFailure`. With no diarization segments the transcript formatter labels every remote line "Others", so the stderr line and the log line are the only traces of the reason.

`recordSystemDiarizationFailure` flattens a multi-line description into one line, prefixes the ISO 8601 time and the text `system diarization failed: `, and appends the line to `meeting-diarization-failures.log` in the support folder. `systemDiarizationFailureLogName` holds that file name and `AppIdentity.supportDirectoryURL` is the default folder. The function creates the folder and the file when they are missing.

The diagnostics bundle is written only when its flag file exists, so this log file carries the reason by default. When the append itself fails, the function writes `[meeting] diarization failure log write failed: ` with the reason to stderr and returns without a crash.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/system-diarization-failure-log.swift` | Shared | line 14: recordSystemDiarizationFailure writes one timestamped line for a failed system speaker labeling run |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | Reports the system speaker labeling failure and passes it to the recorder |
| `native/muesli-native/sources/muesli-native-app/meeting-session-diagnostics.swift` | Shared | line 172: MeetingSessionDiagnostics carries the failure log helper as an extension |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-session-diagnostics-tests.swift` | Automated test | Calls `recordSystemDiarizationFailure` with a temporary folder and checks the written line and its order |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/system-diarization-failure.md`
- Origin: fork-added (system-diarization-failure-signal)

Related references:
- [speaker-labels.md](speaker-labels.md) - Speaker labels
- [diarize-microphone.md](diarize-microphone.md) - Identify in-room speakers
