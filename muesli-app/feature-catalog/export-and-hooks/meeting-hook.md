---
title: "Post-meeting hook"
description: "The post-meeting hook runs an executable the user chooses after each completed meeting and records the run in a log."
trigger_phrases:
  - "post-meeting hook"
  - "enable post-meeting hook"
  - "meeting hook script"
  - "meeting hook timeout"
version: 1.0.0.0
---

# Post-meeting hook

## 1. OVERVIEW

The post-meeting hook runs an executable the user chooses after each completed meeting and records the run in a log.

The user meets it in Settings, in the "Advanced" section, where "Enable post-meeting hook" turns it on, "Hook script" picks the file and "Timeout" sets the limit. In this fork, the log reports the real exit status and rotates into `meeting-hook.log.1`, the payload carries optional meeting details and a timeout signals the process group the hook leads.

---

## 2. HOW IT WORKS

`MeetingHookRunner` builds a `MeetingHookEvent` in `dispatchCompletedMeetingHook`, with `schemaVersion` 1, the event "meeting.completed", the kind "meeting", the meeting id and the completion time. It then runs the hook away from the work that saved the meeting.

`executeIfConfigured` needs `meetingHookEnabled` and an absolute `meetingHookPath` that names an existing runnable file. It starts the file directly, writes the JSON payload to standard input, discards standard output and keeps up to `maxLoggedStandardErrorBytes` of standard error. It closes standard input after the write. An empty path, a relative path, a missing file or a file that is not runnable each end the run with a log line.

The runner waits up to `meetingHookTimeoutSeconds`, never less than 1. On timeout it sends `SIGTERM` to the process group the hook leads or to the hook alone when it does not lead a group. It waits up to one second and then sends `SIGKILL`, to a group in every case and to a lone hook only when it still runs. The log names each step. A successful run writes "started" and then "completed" with `exit=0`. A failed run writes "failed" with the exit status or the signal. A timeout writes "timed out". A failed or timed out run adds a bounded `stderr=` excerpt. Past `maxLogBytes` the log moves to `meeting-hook.log.1`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-hook-runner.swift` | Shared | line 63: MeetingHookRunner builds the payload, runs the executable and writes the log |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10273: persistCompletedMeetingResultAndDispatchHook dispatches the hook after the meeting is stored |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 3773: meetingHookPathPicker chooses and clears the hook executable |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `meeting_hook` switch |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-hook-runner-tests.swift` | Automated test | Covers the payload, the timeout kill and the log rotation, and checks the recorded exit status and signal |
| `native/muesli-native/tests/muesli-tests/meeting-hook-integration-tests.swift` | Automated test | Checks that one hook event follows a stored meeting and carries its id and end time |

---

## 4. SOURCE METADATA

- Group: Export and hooks
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `export-and-hooks/meeting-hook.md`
- Origin: fork-changed (harden-meeting-hook-runner)

Related references:
- [auto-export.md](auto-export.md) - Writes each finished meeting to a folder
- [meeting-export.md](meeting-export.md) - Writes one meeting from its Export menu
