---
title: "Privacy mode"
description: "Privacy mode keeps new activity temporary and saves only meetings and their recordings."
trigger_phrases:
  - "privacy mode"
  - "private mode"
  - "stop saving activity"
  - "local content retention"
version: 1.0.0.0
---

# Privacy mode

## 1. OVERVIEW

Privacy mode keeps new activity temporary and saves only meetings and their recordings.

The user meets the control in the Timeline header under the "Privacy" label. The control offers "On" and "Off" for `private_mode`.

---

## 2. HOW IT WORKS

Turning the control on calls `setPrivateMode`. That updates `ContentPrivacy`, stores `muesli.privateMode` in UserDefaults, clears temporary chat state, refreshes the recap clock, pauses visual memory capture and tells the Cotypist service that the privacy state changed.

While `ContentPrivacy` is enabled, `beginWrite` rejects new writes from captured sessions with `Failure.ephemeralContent`. `mayLogContent` turns false, so log descriptions drop content. The Timeline notice says only meetings and their recordings are saved. It adds that Time Turner and Cotypist are paused.

The Timeline help text notes that switching clears temporary chats. It also says that history from other devices still syncs and that cloud providers still process requests. Privacy mode is separate from anonymous analytics. `TelemetryPrivacyGate` keeps its own device-local `muesli.disableAnonymousAnalytics` preference.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/telemetry-privacy.swift` | Shared | line 11: TelemetryPrivacyGate holds the separate analytics preference |
| `native/muesli-native/sources/muesli-core/content-privacy.swift` | Shared | line 7: ContentPrivacy enforces local content retention |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 24: privateModeDefinition defines the Privacy mode control |
| `native/muesli-native/sources/muesli-native-app/timeline-view.swift` | Handler | line 187: privacyControl renders the Privacy control and its notice |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Handler | Pauses ambient capture while privacy mode is on |
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Shared | line 47: privacyChanged clears captured text and cancels suggestion work |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/content-privacy-tests.swift` | Automated test | Covers session revocation, refused writes and private chat storage |
| `native/muesli-native/tests/muesli-tests/telemetry-privacy-tests.swift` | Automated test | Covers the separate analytics preference and transport gate |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/privacy-mode.md`
- Origin: upstream

Related references:
- [analytics-opt-out.md](analytics-opt-out.md) - Stops anonymous analytics
- [clear-history.md](clear-history.md) - Deletes saved history
