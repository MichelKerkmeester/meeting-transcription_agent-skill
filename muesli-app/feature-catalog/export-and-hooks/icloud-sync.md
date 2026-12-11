---
title: "iCloud sync"
description: "iCloud sync keeps dictations and meetings in the user's private iCloud database so a paired device can read the same text."
trigger_phrases:
  - "icloud sync"
  - "sync with icloud"
  - "sync now"
  - "private icloud text sync"
version: 1.0.0.0
---

# iCloud sync

## 1. OVERVIEW

iCloud sync keeps dictations and meetings in the user's private iCloud database so a paired device can read the same text.

The user meets it in Settings, in the "iCloud Sync" section, where the app shows the sync state, the last sync time and the action for the current state.

---

## 2. HOW IT WORKS

`MuesliICloudSyncEngine` defines the `MuesliSyncZone` zone and the `MuesliTextRecord` and `MuesliBridgeDevice` record types in the container `iCloud.com.mueslihq.muesli`. `prepareForCKSyncEngine` creates the zone when it is missing and resets the stored cloud metadata after a recreated zone. `hasRequiredEntitlement` reads the iCloud container entitlements, and the app turns sync off when they are absent. In this fork the build signs the app without those entitlements, so sync stays off.

The app syncs after a local change and when the user presses "Sync now". `MuesliCKSyncEngine` sends the local text records and applies the remote ones. `ICloudSyncResult` counts the uploaded and downloaded dictations and meetings, and the settings pane shows the last sync time as "Last synced:".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-icloud-sync-engine.swift` | Shared | line 434: MuesliICloudSyncEngine defines the sync zone, the record types and the entitlement check |
| `native/muesli-native/sources/muesli-native-app/muesli-ck-sync-engine.swift` | Shared | Runs the CloudKit sync engine for the private zone |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 2660: performICloudSync starts a sync the user asked for |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 776: syncSettingsPane shows the sync state and its actions |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-ck-sync-engine-tests.swift` | Automated test | Checks the sync record encoding and the account and conflict error checks |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks the sync zone record encoding, the upload ordering of a fetched remote record and the expired change token check |

---

## 4. SOURCE METADATA

- Group: Export and hooks
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `export-and-hooks/icloud-sync.md`
- Origin: fork-changed (local-build-settings)

Related references:
- [iphone-bridge.md](iphone-bridge.md) - Pairs a phone or tablet with the same sync
- [sync-origin.md](sync-origin.md) - Marks a record that arrived from another device
