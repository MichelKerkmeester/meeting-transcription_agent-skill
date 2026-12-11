---
title: "Clear history"
description: "Clear history deletes every saved dictation or every saved meeting after a destructive confirmation in the General settings pane."
trigger_phrases:
  - "clear history"
  - "clear dictation history"
  - "clear meeting history"
  - "delete saved meetings"
  - "delete all dictations"
version: 1.0.0.0
---

# Clear history

## 1. OVERVIEW

Clear history deletes every saved dictation or every saved meeting after a destructive confirmation in the General settings pane.

A user reaches it from the "Data" group in Settings.

---

## 2. HOW IT WORKS

### The confirmation

The "Data" group in the "General" settings pane holds the buttons "Clear dictation history" and "Clear meeting history". Both buttons only set `pendingDataDestruction`, and that value presents one alert built from `PendingDataDestruction`. The alert title is "Clear dictation history?" or "Clear meeting history?", the message names what the button removes and the destructive button reads "Clear Dictations" or "Clear Meetings". "Cancel" closes the alert and touches nothing.

### Clearing dictations

Confirming calls `clearDictationHistory`. The call refuses with the alert "Dictation is in progress" while a dictation, a recovery or an audio import runs. Otherwise it marks an audio import as active, discards the saved failure recordings and clears the dictations in a detached task, then refreshes the failed dictation list and the history window. A failure shows "Couldn't Clear Dictation History".

### Clearing meetings

Confirming calls `clearMeetingHistory`. It refuses with "Couldn't Clear Meeting History" while a meeting records, starts or still processes. It deletes the saved recordings and the waveform cache first and stops when the audio files cannot be removed, so the meeting rows stay in place. On success it clears the meeting rows, resets the selected meeting and reloads the history window. The clear also deletes the saved speaker rows. That removes the voice samples behind the People page and the speaker names assigned from them. The "Clear meeting history" button stays disabled while a meeting records.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 156: pendingDataDestruction selects the alert and its confirm button |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `clearDictationHistory` and `clearMeetingHistory` delete the history and refuse while work runs |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `clearDictations` and `clearMeetings` blank the saved rows and mark them deleted |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1188: clearSpeakerRows deletes every speaker table, so the voice samples and the assigned names go with the history |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-test-lifecycle-tests.swift` | Automated test | Calls `clearDictationHistory` and expects the dictations and the recovery folder to be gone |
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Calls `clearMeetingHistory` and expects the saved recordings and waveform cache to be removed |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/clear-history.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [storage-usage.md](storage-usage.md) - Local storage usage
- [settings-window.md](settings-window.md) - Settings window and panes
- [voice-samples.md](../meetings-library/voice-samples.md) - The voice samples that clearing meeting history deletes
