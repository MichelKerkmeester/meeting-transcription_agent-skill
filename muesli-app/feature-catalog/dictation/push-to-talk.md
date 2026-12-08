---
title: "Hold to talk"
description: "Holding the dictation shortcut records while the key is down, and releasing it stops the take."
trigger_phrases:
  - "hold to talk"
  - "push to talk"
  - "hold the shortcut to record"
  - "push to talk dictation"
version: 1.0.0.0
---

# Hold to talk

## 1. OVERVIEW

Holding the dictation shortcut records while the key is down, and releasing it stops the take.

The user meets the mode in the "Shortcuts" screen as a switch in the "Dictation" section, next to a caption that reads "Hold to record, release to transcribe" while the shortcut is not a toggle combination.

---

## 2. HOW IT WORKS

While the user holds the shortcut, `HotkeyMonitor` arms the session on key down and starts recording after the activation delay. Releasing the key calls `handleStop`, which ends the audio session and sends the take to transcription. If the key comes up before recording starts, the monitor calls `onCancel` and keeps no take. With double tap on, a short tap delays that call through `scheduleArmCancel` for the double tap window.

For a key combination, the `pushToTalk` activation ends the session when the chord key or one of its modifiers is released. `finishCombinationPushToTalk` calls `onStop` after recording started and `onCancel` when the take was only prepared.

The `PermissionProfile` of `PushToTalkEnablementPolicy` chooses the `.paste` or `.voiceNote` permission set. The `.paste` set also requires Accessibility. When permissions are missing, `missingPermissionsMessage` states them, for example "Grant Microphone, Accessibility, and Input Monitoring to use Push to Talk." A pending enable is stored by `PushToTalkEnablementIntentStore` under `pushToTalk.pendingEnable`, and the app asks for the missing permissions. `reconcilePendingPushToTalkEnableIfReady` retries the enable after onboarding, and the monitor starts when the permission profile is satisfied.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/push-to-talk-enablement-policy.swift` | Shared | line 31: PushToTalkEnablementPolicy decides when the dictation monitor may start and which permissions the chosen use case needs |
| `native/muesli-native/sources/muesli-native-app/hotkey-monitor.swift` | Handler | Runs the held-key gesture and reports the start and stop callbacks |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | updatePushToTalkEnabled applies the switch, stores a pending request and starts or stops the monitor |
| `native/muesli-native/sources/muesli-native-app/shortcuts-view.swift` | Handler | Shows the "Dictation" section with the switch and the permission message |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `push_to_talk` setting with the label "Push to talk dictation" |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores `enablePushToTalk` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/push-to-talk-enablement-policy-tests.swift` | Automated test | Covers the start gate, the permission outcomes and the pending enable policy |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/push-to-talk.md`
- Origin: upstream

Related references:
- [dictation-hotkey.md](dictation-hotkey.md) - The shortcut that runs dictation
- [press-to-toggle.md](press-to-toggle.md) - Press the shortcut to start and stop
